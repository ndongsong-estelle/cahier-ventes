<?php

namespace App\Http\Controllers;

use App\Models\Payment;
use App\Models\Sale;
use App\Services\SaleService;
use App\Support\ApiError;
use App\Support\CurrentStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

/** Ventes et paiements (01 §7, §11). Clé d'idempotence = UUID généré par l'app. */
class SaleController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Sale::with(['customer', 'payments', 'items', 'user'])->orderByDesc('sold_at')->limit(200);
        if (! CurrentStore::can('sales.view_all')) {
            $query->where('user_id', $request->user()->id);
        }
        if ($request->filled('from')) {
            $query->where('sold_at', '>=', Carbon::parse($request->query('from')));
        }
        if ($request->filled('to')) {
            $query->where('sold_at', '<', Carbon::parse($request->query('to')));
        }
        if ($request->filled('status')) {
            $query->where('status', $request->query('status'));
        }
        if ($request->filled('customer_id')) {
            $query->where('customer_id', $request->query('customer_id'));
        }

        return response()->json(['sales' => $query->get()->map->toApi()]);
    }

    public function show(Request $request, string $id): JsonResponse
    {
        return response()->json(['sale' => $this->find($request, $id)->toApi()]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'id' => 'required|uuid',
            'items' => 'required|array|min:1|max:100',
            'items.*.product_id' => 'required|uuid',
            'items.*.quantity' => 'required|integer|min:1|max:100000',
            'discount' => 'nullable|array',
            'discount.type' => 'nullable|in:none,fixed,percent',
            'discount.value' => 'nullable|integer|min:0|max:1000000000',
            'customer_id' => 'nullable|uuid',
            'customer' => 'nullable|array',
            'customer.id' => 'required_with:customer|uuid',
            'customer.name' => 'required_with:customer|string|min:1|max:80',
            'customer.phone' => 'nullable|string|max:20',
            'payment' => 'nullable|array',
            'payment.id' => 'required_with:payment|uuid',
            'payment.amount' => 'required_with:payment|integer|min:0|max:1000000000',
            'payment.method' => 'required_with:payment|in:'.implode(',', Payment::METHODS),
            'sold_at' => 'nullable|date',
        ]);
        if (($data['discount']['type'] ?? null) === 'percent' && ($data['discount']['value'] ?? 0) > 100) {
            return ApiError::make('discount_too_big', 'La remise ne peut pas dépasser 100 %.', 422);
        }

        // Double envoi (réseau coupé après l'enregistrement) : on renvoie la vente déjà créée.
        $existing = Sale::withoutGlobalScope('store')->find($data['id']);
        if ($existing) {
            return $existing->store_id === CurrentStore::id()
                ? response()->json(['sale' => $existing->toApi(), 'replayed' => true])
                : ApiError::make('id_taken', 'Identifiant déjà utilisé.', 409);
        }

        if (CurrentStore::get()->salesBlocked()) {
            return ApiError::make('subscription_expired', 'Votre abonnement a expiré : les nouvelles ventes sont bloquées. Contactez Ladons pour le renouveler.', 403);
        }

        $store = CurrentStore::get();
        if ($store->saleNeedsVerification(isset($data['sold_at']) ? Carbon::parse($data['sold_at']) : null)) {
            return ApiError::make('phone_unverified', 'Vérifiez le numéro du propriétaire sur WhatsApp pour continuer à vendre.', 403);
        }

        $sale = SaleService::create($store, $request->user()->id, $data);
        if ($sale instanceof JsonResponse) {
            return $sale;
        }
        $store->notePhoneCheck();
        $received = (int) ($data['payment']['amount'] ?? 0);

        return response()->json([
            'sale' => $sale->fresh()->toApi(),
            // Monnaie à rendre quand le client donne plus que le total.
            'change' => max(0, $received - $sale->net),
            // L'app sait tout de suite s'il faut relancer ou bloquer, sans attendre /me.
            'phone_check' => $store->phoneCheck(),
        ], 201);
    }

    public function pay(Request $request, string $id): JsonResponse
    {
        $data = $request->validate([
            'id' => 'required|uuid',
            'amount' => 'required|integer|min:1|max:1000000000',
            'method' => 'required|in:'.implode(',', Payment::METHODS),
        ]);
        $sale = $this->find($request, $id);

        $existing = Payment::withoutGlobalScope('store')->find($data['id']);
        if ($existing) {
            return $existing->sale_id === $sale->id
                ? response()->json(['payment' => $existing->toApi(), 'sale' => $sale->fresh()->toApi(), 'replayed' => true])
                : ApiError::make('id_taken', 'Identifiant déjà utilisé.', 409);
        }
        if ($sale->status === Sale::CANCELLED) {
            return ApiError::make('cancelled', 'Cette vente est annulée.', 409);
        }

        $payment = SaleService::pay($sale, $request->user()->id, $data);
        if ($payment instanceof JsonResponse) {
            return $payment;
        }

        return response()->json(['payment' => $payment->toApi(), 'sale' => $sale->fresh()->toApi()], 201);
    }

    public function refund(Request $request, string $id): JsonResponse
    {
        $data = $request->validate([
            'id' => 'required|uuid',
            'amount' => 'required|integer|min:1|max:1000000000',
            'method' => 'required|in:'.implode(',', Payment::METHODS),
            'reason' => 'required|string|min:2|max:160',
        ], ['reason.required' => 'Indiquez le motif.']);
        $sale = $this->find($request, $id);
        if (Payment::withoutGlobalScope('store')->whereKey($data['id'])->exists()) {
            return response()->json(['sale' => $sale->fresh()->toApi(), 'replayed' => true]);
        }
        $payment = SaleService::refund($sale, $request->user()->id, $data);
        if ($payment instanceof JsonResponse) {
            return $payment;
        }

        return response()->json(['payment' => $payment->toApi(), 'sale' => $sale->fresh()->toApi()], 201);
    }

    public function cancel(Request $request, string $id): JsonResponse
    {
        $data = $request->validate(['reason' => 'required|string|min:2|max:160'], ['reason.required' => 'Indiquez le motif.']);
        $sale = SaleService::cancel(Sale::findOrFail($id), $request->user()->id, trim($data['reason']));
        if ($sale instanceof JsonResponse) {
            return $sale;
        }

        return response()->json(['sale' => $sale->fresh()->toApi()]);
    }

    /** Le vendeur ne voit que ses ventes ; les autres rôles, tout le magasin. */
    private function find(Request $request, string $id): Sale
    {
        $query = Sale::query();
        if (! CurrentStore::can('sales.view_all')) {
            $query->where('user_id', $request->user()->id);
        }

        return $query->findOrFail($id);
    }
}
