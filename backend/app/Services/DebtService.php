<?php

namespace App\Services;

use App\Models\Customer;
use App\Models\Payment;
use App\Models\Sale;
use App\Pdf\ReceiptPdf;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/** Soldes et paiements de dette (01 §8). Le solde est toujours calculé, jamais stocké. */
class DebtService
{
    /**
     * Soldes par client : Σ(net des ventes non annulées) − Σ(paiements de ces ventes).
     *
     * @return Collection<string, array{balance: int, since: ?string, bought: int, paid: int, credit: bool}>
     */
    public static function balances(?array $customerIds = null): Collection
    {
        $sales = Sale::query()->whereNotNull('customer_id')->where('status', '!=', Sale::CANCELLED)
            ->when($customerIds !== null, fn ($q) => $q->whereIn('customer_id', $customerIds))
            ->withSum('payments as paid_sum', 'amount')
            ->get(['id', 'customer_id', 'net', 'sold_at', 'credit']);

        return $sales->groupBy('customer_id')->map(function (Collection $rows) {
            $open = $rows->filter(fn ($s) => $s->net - (int) $s->paid_sum > 0)->sortBy('sold_at');

            return [
                'balance' => (int) $rows->sum(fn ($s) => max(0, $s->net - (int) $s->paid_sum)),
                'since' => $open->first()?->sold_at?->toIso8601String(),
                'bought' => (int) $rows->sum('net'),
                'paid' => (int) $rows->sum(fn ($s) => (int) $s->paid_sum),
                'credit' => $rows->contains(fn ($s) => $s->credit),
            ];
        });
    }

    public static function balance(Customer $customer): int
    {
        return self::balances([$customer->id])->get($customer->id)['balance'] ?? 0;
    }

    /**
     * Paiement d'une dette réparti sur les ventes non soldées, de la plus ancienne à la plus récente.
     * Refusé au-delà du solde. Idempotent : l'identifiant devient le group_id des lignes créées.
     *
     * @return Collection<int, Payment>|JsonResponse
     */
    public static function pay(Customer $customer, int $userId, array $data): Collection|JsonResponse
    {
        return DB::transaction(function () use ($customer, $userId, $data) {
            $sales = Sale::where('customer_id', $customer->id)->where('status', '!=', Sale::CANCELLED)
                ->orderBy('sold_at')->orderBy('created_at')->lockForUpdate()->get();
            $balance = 0;
            foreach ($sales as $sale) {
                $balance += $sale->remaining();
            }
            if ($data['amount'] > $balance) {
                return response()->json([
                    'code' => 'amount_too_big',
                    'message' => $balance === 0
                        ? __('Ce client ne doit rien.')
                        : __(':name ne doit que :amount.', ['name' => $customer->name, 'amount' => ReceiptPdf::fcfa($balance)]),
                    'max' => $balance,
                ], 422);
            }

            $left = $data['amount'];
            $created = collect();
            foreach ($sales as $sale) {
                if ($left === 0) {
                    break;
                }
                $part = min($left, $sale->remaining());
                if ($part === 0) {
                    continue;
                }
                $created->push(Payment::create([
                    'id' => $created->isEmpty() ? $data['id'] : (string) Str::uuid(),
                    'store_id' => $sale->store_id,
                    'sale_id' => $sale->id,
                    'customer_id' => $customer->id,
                    'amount' => $part,
                    'method' => $data['method'],
                    'group_id' => $data['id'],
                    'user_id' => $userId,
                    'paid_at' => now(),
                ]));
                $sale->refreshStatus();
                $left -= $part;
            }

            return $created;
        });
    }
}
