<?php

namespace App\Services;

use App\Models\Customer;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Sale;
use App\Models\StockMovement;
use App\Models\Store;
use App\Pdf\ReceiptPdf;
use App\Support\ApiError;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Enregistrement d'une vente : tout est recalculé ici (prix, remise, totaux, statut, stock),
 * dans une seule transaction, avec un seul décrément de stock par vente.
 */
class SaleService
{
    /** Remise convertie en FCFA : % arrondi à l'entier inférieur, jamais plus que le brut. */
    public static function discount(int $gross, string $type, int $value): int
    {
        return match ($type) {
            'percent' => intdiv($gross * min(100, max(0, $value)), 100),
            'fixed' => $value,
            default => 0,
        };
    }

    /**
     * @param  array{id: string, items: array, discount?: array, customer_id?: ?string, customer?: ?array, payment?: ?array, sold_at?: ?string}  $data
     * @return Sale|JsonResponse vente créée, ou erreur métier lisible par l'app
     */
    public static function create(Store $store, int $userId, array $data): Sale|JsonResponse
    {
        return DB::transaction(function () use ($store, $userId, $data) {
            // Quantités regroupées par article : un seul décrément par article et par vente.
            $wanted = [];
            foreach ($data['items'] as $line) {
                $wanted[$line['product_id']] = ($wanted[$line['product_id']] ?? 0) + (int) $line['quantity'];
            }
            $products = Product::whereIn('id', array_keys($wanted))->whereNull('archived_at')
                ->lockForUpdate()->get()->keyBy('id');
            if ($products->count() !== count($wanted)) {
                return ApiError::make('unknown_product', 'Un article de la vente est introuvable.', 422);
            }

            $short = [];
            foreach ($wanted as $id => $qty) {
                $p = $products[$id];
                if ($p->track_stock && $qty > $p->stock_quantity) {
                    $short[] = ['product_id' => $id, 'name' => $p->name, 'available' => $p->stock_quantity, 'wanted' => $qty];
                }
            }
            if ($short) {
                return response()->json([
                    'code' => 'stock_insufficient',
                    'message' => count($short) === 1
                        ? __('Il ne reste que :available « :name ».', ['available' => $short[0]['available'], 'name' => $short[0]['name']])
                        : __('Le stock ne suffit pas pour certains articles.'),
                    'items' => $short,
                ], 422);
            }

            $gross = 0;
            $lines = [];
            foreach ($data['items'] as $line) {
                $p = $products[$line['product_id']];
                $total = $p->selling_price * (int) $line['quantity'];
                $gross += $total;
                $lines[] = [
                    'product_id' => $p->id, 'name' => $p->name, 'unit_price' => $p->selling_price,
                    'purchase_price' => $p->purchase_price, 'quantity' => (int) $line['quantity'], 'total' => $total,
                ];
            }

            $type = $data['discount']['type'] ?? 'none';
            $value = (int) ($data['discount']['value'] ?? 0);
            $discount = self::discount($gross, $type, $value);
            if ($discount > $gross) {
                return ApiError::make('discount_too_big', 'La remise dépasse le total.', 422);
            }
            $net = $gross - $discount;

            $received = (int) ($data['payment']['amount'] ?? 0);
            $paid = min($received, $net);
            $customerId = self::customer($store, $data);
            if ($net - $paid > 0 && $customerId === null) {
                return ApiError::make('customer_required', 'Choisissez le client : la vente n’est pas entièrement payée.', 422);
            }

            $store = Store::lockForUpdate()->find($store->id);
            $store->increment('receipt_seq');
            $soldAt = isset($data['sold_at']) ? Carbon::parse($data['sold_at']) : now();
            // Une date d'appareil dans le futur ne fausse pas les périodes.
            if ($soldAt->isFuture()) {
                $soldAt = now();
            }

            $sale = Sale::create([
                'id' => $data['id'],
                'store_id' => $store->id,
                'number' => 'R-'.str_pad((string) $store->receipt_seq, 6, '0', STR_PAD_LEFT),
                'user_id' => $userId,
                'customer_id' => $customerId,
                'gross' => $gross,
                'discount_type' => $discount > 0 ? $type : 'none',
                'discount_value' => $discount > 0 ? $value : 0,
                'discount' => $discount,
                'net' => $net,
                'status' => Sale::statusFor($net, $paid),
                'credit' => $net - $paid > 0,
                'sold_at' => $soldAt,
            ]);
            $sale->items()->createMany($lines);

            foreach ($wanted as $id => $qty) {
                $p = $products[$id];
                if ($p->track_stock) {
                    $p->forceFill(['stock_quantity' => $p->stock_quantity - $qty])->save();
                    StockMovement::create([
                        'store_id' => $store->id, 'product_id' => $id, 'type' => 'sale', 'quantity' => -$qty,
                        'quantity_after' => $p->stock_quantity, 'user_id' => $userId, 'sale_id' => $sale->id,
                    ]);
                }
            }

            if ($paid > 0) {
                Payment::create([
                    'id' => $data['payment']['id'],
                    'store_id' => $store->id,
                    'sale_id' => $sale->id,
                    'customer_id' => $customerId,
                    'amount' => $paid,
                    'method' => $data['payment']['method'] ?? 'cash',
                    'user_id' => $userId,
                    'paid_at' => $soldAt,
                ]);
            }

            return $sale;
        });
    }

    /** Client existant (customer_id) ou créé avec la vente (customer : id, nom, téléphone). */
    private static function customer(Store $store, array $data): ?string
    {
        if (! empty($data['customer']['id'])) {
            $c = Customer::withoutGlobalScope('store')->find($data['customer']['id']);
            if ($c && $c->store_id !== $store->id) {
                throw ValidationException::withMessages(['customer' => 'Client introuvable.']);
            }

            return ($c ?? Customer::create([
                'id' => $data['customer']['id'],
                'store_id' => $store->id,
                'name' => trim($data['customer']['name']),
                'phone' => $data['customer']['phone'] ?? null,
            ]))->id;
        }
        if (! empty($data['customer_id'])) {
            return Customer::findOrFail($data['customer_id'])->id;
        }

        return null;
    }

    /** Paiement sur une vente : jamais plus que le reste. */
    public static function pay(Sale $sale, int $userId, array $data): Payment|JsonResponse
    {
        return DB::transaction(function () use ($sale, $userId, $data) {
            $sale = Sale::lockForUpdate()->findOrFail($sale->id);
            $remaining = $sale->remaining();
            if ($data['amount'] > $remaining) {
                return response()->json([
                    'code' => 'amount_too_big',
                    'message' => __('Le reste à payer est de :amount.', ['amount' => ReceiptPdf::fcfa($remaining)]),
                    'max' => $remaining,
                ], 422);
            }
            $payment = Payment::create([
                'id' => $data['id'],
                'store_id' => $sale->store_id,
                'sale_id' => $sale->id,
                'customer_id' => $sale->customer_id,
                'amount' => $data['amount'],
                'method' => $data['method'],
                'group_id' => $data['group_id'] ?? null,
                'user_id' => $userId,
                'paid_at' => now(),
            ]);
            $sale->refreshStatus();

            return $payment;
        });
    }

    /** Remboursement d'un paiement (correction ou retour d'argent) : ligne négative, jamais plus que le payé. */
    public static function refund(Sale $sale, int $userId, array $data): Payment|JsonResponse
    {
        return DB::transaction(function () use ($sale, $userId, $data) {
            $sale = Sale::lockForUpdate()->findOrFail($sale->id);
            $paid = $sale->paid();
            if ($data['amount'] > $paid) {
                return response()->json([
                    'code' => 'amount_too_big',
                    'message' => __('Au plus :amount ont été payés.', ['amount' => ReceiptPdf::fcfa($paid)]),
                    'max' => $paid,
                ], 422);
            }
            $payment = Payment::create([
                'id' => $data['id'],
                'store_id' => $sale->store_id,
                'sale_id' => $sale->id,
                'customer_id' => $sale->customer_id,
                'amount' => -$data['amount'],
                'method' => $data['method'],
                'kind' => 'refund',
                'reason' => $data['reason'],
                'user_id' => $userId,
                'paid_at' => now(),
            ]);
            $sale->refreshStatus();

            return $payment;
        });
    }

    /** Annulation : motif obligatoire, stock restauré, remboursements créés, historique gardé. */
    public static function cancel(Sale $sale, int $userId, string $reason): Sale|JsonResponse
    {
        return DB::transaction(function () use ($sale, $userId, $reason) {
            $sale = Sale::lockForUpdate()->findOrFail($sale->id);
            if ($sale->status === Sale::CANCELLED) {
                return ApiError::make('already_cancelled', 'Cette vente est déjà annulée.', 409);
            }

            foreach (StockMovement::where('sale_id', $sale->id)->where('type', 'sale')->get() as $m) {
                $p = Product::lockForUpdate()->find($m->product_id);
                if ($p && $p->track_stock) {
                    $p->forceFill(['stock_quantity' => $p->stock_quantity - $m->quantity])->save();
                }
                StockMovement::create([
                    'store_id' => $sale->store_id, 'product_id' => $m->product_id, 'type' => 'cancel',
                    'quantity' => -$m->quantity, 'quantity_after' => $p?->track_stock ? $p->stock_quantity : null,
                    'reason' => $reason, 'user_id' => $userId, 'sale_id' => $sale->id,
                ]);
            }

            // Remboursement par moyen de paiement : nouvelles lignes négatives.
            foreach ($sale->payments()->get()->groupBy('method') as $method => $rows) {
                $sum = (int) $rows->sum('amount');
                if ($sum > 0) {
                    Payment::create([
                        'id' => (string) Str::uuid(),
                        'store_id' => $sale->store_id,
                        'sale_id' => $sale->id,
                        'customer_id' => $sale->customer_id,
                        'amount' => -$sum,
                        'method' => $method,
                        'kind' => 'refund',
                        'user_id' => $userId,
                        'paid_at' => now(),
                    ]);
                }
            }

            $sale->forceFill([
                'status' => Sale::CANCELLED,
                'cancelled_at' => now(),
                'cancelled_by' => $userId,
                'cancel_reason' => $reason,
            ])->save();

            return $sale;
        });
    }
}
