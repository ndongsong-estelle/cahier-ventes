<?php

namespace App\Http\Controllers;

use App\Models\Customer;
use App\Models\Payment;
use App\Models\Sale;
use App\Services\DebtService;
use App\Support\ApiError;
use App\Support\CurrentStore;
use App\Support\PhoneNumber;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Clients, soldes, historique et dettes (01 §8). */
class CustomerController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Customer::orderBy('name');
        if ($search = trim((string) $request->query('search'))) {
            $query->where(fn ($q) => $q->where('name', 'like', "%$search%")->orWhere('phone', 'like', "%$search%"));
        }
        $customers = $query->limit(500)->get();
        $balances = DebtService::balances($customers->pluck('id')->all());

        return response()->json([
            'customers' => $customers->map(fn (Customer $c) => $c->brief() + [
                'balance' => $balances->get($c->id)['balance'] ?? 0,
            ]),
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'id' => 'required|uuid',
            'name' => 'required|string|min:1|max:80',
            'phone' => 'nullable|string|max:20',
            'note' => 'nullable|string|max:255',
        ]);
        $existing = Customer::withoutGlobalScope('store')->find($data['id']);
        if ($existing) {
            return $existing->store_id === CurrentStore::id()
                ? response()->json(['customer' => $existing->brief() + ['balance' => DebtService::balance($existing)]])
                : ApiError::make('id_taken', 'Identifiant déjà utilisé.', 409);
        }
        if (($phone = $this->phone($data)) === false) {
            return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
        }
        $customer = Customer::create(['id' => $data['id'], 'name' => trim($data['name']), 'phone' => $phone, 'note' => $data['note'] ?? null]);

        return response()->json(['customer' => $customer->brief() + ['balance' => 0]], 201);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $customer = Customer::findOrFail($id);
        $data = $request->validate([
            'name' => 'sometimes|required|string|min:1|max:80',
            'phone' => 'sometimes|nullable|string|max:20',
            'note' => 'sometimes|nullable|string|max:255',
        ]);
        if (array_key_exists('phone', $data)) {
            if (($phone = $this->phone($data)) === false) {
                return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
            }
            $data['phone'] = $phone;
        }
        $customer->update($data);

        return response()->json(['customer' => $customer->brief() + ['balance' => DebtService::balance($customer)]]);
    }

    /** Fiche : coordonnées, achats, paiements, solde. */
    public function show(string $id): JsonResponse
    {
        $customer = Customer::findOrFail($id);
        $b = DebtService::balances([$customer->id])->get($customer->id);
        $sales = Sale::with(['payments', 'items', 'customer', 'user'])->where('customer_id', $customer->id)
            ->orderByDesc('sold_at')->limit(100)->get();
        $payments = Payment::where('customer_id', $customer->id)->orderByDesc('paid_at')->orderByDesc('created_at')->limit(200)->get();

        return response()->json([
            'customer' => $customer->brief() + [
                'note' => $customer->note,
                'balance' => $b['balance'] ?? 0,
                'since' => $b['since'] ?? null,
                'total_bought' => $b['bought'] ?? 0,
                'total_paid' => $b['paid'] ?? 0,
            ],
            'sales' => $sales->map->toApi(),
            'payments' => $payments->map->toApi(),
        ]);
    }

    public function balance(string $id): JsonResponse
    {
        $customer = Customer::findOrFail($id);
        $b = DebtService::balances([$customer->id])->get($customer->id);

        return response()->json(['balance' => $b['balance'] ?? 0, 'total_bought' => $b['bought'] ?? 0, 'total_paid' => $b['paid'] ?? 0]);
    }

    public function pay(Request $request, string $id): JsonResponse
    {
        $data = $request->validate([
            'id' => 'required|uuid',
            'amount' => 'required|integer|min:1|max:1000000000',
            'method' => 'required|in:'.implode(',', Payment::METHODS),
        ]);
        $customer = Customer::findOrFail($id);

        $replay = Payment::where('group_id', $data['id'])->get();
        if ($replay->isNotEmpty() || Payment::withoutGlobalScope('store')->whereKey($data['id'])->exists()) {
            return $replay->isNotEmpty() && $replay->first()->customer_id === $customer->id
                ? response()->json(['payments' => $replay->map->toApi(), 'balance' => DebtService::balance($customer), 'replayed' => true])
                : ApiError::make('id_taken', 'Identifiant déjà utilisé.', 409);
        }

        $created = DebtService::pay($customer, $request->user()->id, $data);
        if ($created instanceof JsonResponse) {
            return $created;
        }

        return response()->json(['payments' => $created->map->toApi(), 'balance' => DebtService::balance($customer)], 201);
    }

    /** Dettes : toutes / en cours / régularisées, avec le total dû. */
    public function debts(Request $request): JsonResponse
    {
        $filter = $request->query('filter', 'open');
        $balances = DebtService::balances();
        $rows = $balances->filter(fn ($b) => match ($filter) {
            'all' => $b['credit'] || $b['balance'] > 0,
            'settled' => $b['credit'] && $b['balance'] === 0,
            default => $b['balance'] > 0,
        });
        $customers = Customer::whereIn('id', $rows->keys()->all())->get()->keyBy('id');

        return response()->json([
            'total_due' => (int) $balances->sum('balance'),
            'customers' => $rows->sortByDesc('balance')->map(fn ($b, $id) => $customers[$id]->brief() + [
                'balance' => $b['balance'], 'since' => $b['since'],
            ])->values(),
        ]);
    }

    /** null = pas de numéro, false = numéro invalide. */
    private function phone(array $data): string|false|null
    {
        if (empty($data['phone'])) {
            return null;
        }

        return PhoneNumber::normalizeCameroon($data['phone']) ?? false;
    }
}
