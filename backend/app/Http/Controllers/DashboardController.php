<?php

namespace App\Http\Controllers;

use App\Models\Customer;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Sale;
use App\Services\DebtService;
use App\Support\CurrentStore;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Validation\ValidationException;

/**
 * Tableau de bord (01 §10). Définitions :
 * ventes = Σ net des ventes non annulées de la période ; encaissé = Σ paiements reçus sur la période
 * (remboursements déduits) ; dettes = soldes restants à ce jour. Une vente à crédit augmente ventes et
 * dettes, pas l'encaissé. Le vendeur ne voit que ses propres ventes du jour.
 */
class DashboardController extends Controller
{
    public const TZ = 'Africa/Douala';

    public function show(Request $request): JsonResponse
    {
        $seller = ! CurrentStore::can('dashboard.store');
        $period = $seller ? 'today' : $request->query('period', 'today');
        [$from, $to, $prevFrom, $prevTo] = $this->bounds($period, $request);
        $userId = $seller ? $request->user()->id : null;

        $sales = fn (Carbon $a, Carbon $b) => Sale::where('status', '!=', Sale::CANCELLED)
            ->whereBetween('sold_at', [$a, $b])
            ->when($userId, fn ($q) => $q->where('user_id', $userId));
        $net = (int) $sales($from, $to)->sum('net');
        $prevNet = (int) $sales($prevFrom, $prevTo)->sum('net');
        $collected = (int) Payment::whereBetween('paid_at', [$from, $to])
            ->when($userId, fn ($q) => $q->where('user_id', $userId))->sum('amount');

        $data = [
            'period' => $period,
            'from' => $from->toIso8601String(),
            'to' => $to->toIso8601String(),
            'sales_net' => $net,
            'sales_count' => $sales($from, $to)->count(),
            'collected' => $collected,
            'trend_percent' => $prevNet > 0 ? (int) round(($net - $prevNet) * 100 / $prevNet) : null,
            'series' => $this->series($period, $from, $to, $userId),
            'latest_sales' => Sale::with('customer')->when($userId, fn ($q) => $q->where('user_id', $userId))
                ->orderByDesc('sold_at')->limit(5)->get()->map(fn (Sale $s) => [
                    'id' => $s->id, 'number' => $s->number, 'net' => $s->net, 'status' => $s->status,
                    'customer' => $s->customer?->name, 'sold_at' => $s->sold_at->toIso8601String(),
                ]),
            'scope' => $seller ? 'mine' : 'store',
        ];

        if (CurrentStore::can('margin')) {
            $data += $this->margin($from, $to);
        }

        if (! $seller) {
            $balances = DebtService::balances();
            $low = Product::whereNull('archived_at')->where('track_stock', true)
                ->where(fn ($q) => $q->where('stock_quantity', '<=', 0)
                    ->orWhere(fn ($q) => $q->whereNotNull('low_stock_threshold')->whereColumn('stock_quantity', '<=', 'low_stock_threshold')))
                ->orderBy('stock_quantity')->limit(10)->get();
            $data += [
                'debts_remaining' => (int) $balances->sum('balance'),
                'customers_with_debt' => $balances->filter(fn ($b) => $b['balance'] > 0)->count(),
                'customers_count' => Customer::count(),
                'products_count' => Product::whereNull('archived_at')->count(),
                'low_stock' => $low->map(fn (Product $p) => [
                    'id' => $p->id, 'name' => $p->name, 'stock_quantity' => $p->stock_quantity, 'stock_state' => $p->stockState(),
                ]),
            ];
        }

        return response()->json($data);
    }

    /**
     * Bénéfice brut estimé sur les lignes qui ont un prix d'achat (copié dans sale_items à la vente).
     * La remise de la vente est répartie sur ses lignes au prorata.
     */
    private function margin(Carbon $from, Carbon $to): array
    {
        $profit = 0;
        $covered = 0;
        $all = 0;
        Sale::with('items')->where('status', '!=', Sale::CANCELLED)->whereBetween('sold_at', [$from, $to])->get()
            ->each(function (Sale $s) use (&$profit, &$covered, &$all) {
                foreach ($s->items as $i) {
                    $lineNet = $s->gross > 0 ? $i->total - intdiv($s->discount * $i->total, $s->gross) : 0;
                    $all += $lineNet;
                    if ($i->purchase_price !== null) {
                        $covered += $lineNet;
                        $profit += $lineNet - $i->purchase_price * $i->quantity;
                    }
                }
            });

        return [
            'gross_profit' => $profit,
            'margin_coverage_percent' => $all > 0 ? (int) round($covered * 100 / $all) : 0,
        ];
    }

    /** @return array{Carbon, Carbon, Carbon, Carbon} période et période précédente de même durée */
    private function bounds(string $period, Request $request): array
    {
        $now = now(self::TZ);
        [$from, $to] = match ($period) {
            'today' => [$now->copy()->startOfDay(), $now->copy()->endOfDay()],
            'yesterday' => [$now->copy()->subDay()->startOfDay(), $now->copy()->subDay()->endOfDay()],
            'week' => [$now->copy()->startOfWeek(Carbon::MONDAY), $now->copy()->endOfWeek(Carbon::SUNDAY)],
            'month' => [$now->copy()->startOfMonth(), $now->copy()->endOfMonth()],
            'custom' => $this->custom($request),
            default => throw ValidationException::withMessages(['period' => 'Période inconnue.']),
        };
        $length = $from->diffInSeconds($to) + 1;
        $prevTo = $from->copy()->subSecond();
        $prevFrom = $period === 'month'
            ? $from->copy()->subMonthNoOverflow()->startOfMonth()
            : $prevTo->copy()->subSeconds($length - 1);

        return [$from->utc(), $to->utc(), $prevFrom->utc(), $prevTo->utc()];
    }

    private function custom(Request $request): array
    {
        $data = $request->validate(['from' => 'required|date', 'to' => 'required|date|after_or_equal:from']);

        return [Carbon::parse($data['from'], self::TZ)->startOfDay(), Carbon::parse($data['to'], self::TZ)->endOfDay()];
    }

    /** Petite courbe : ventes par heure (jour) ou par jour (semaine, mois, période). */
    private function series(string $period, Carbon $from, Carbon $to, ?int $userId): array
    {
        $byHour = in_array($period, ['today', 'yesterday'], true);
        $buckets = [];
        $cursor = $from->copy()->timezone(self::TZ);
        $end = $to->copy()->timezone(self::TZ);
        while ($cursor <= $end && count($buckets) < 62) {
            $buckets[$cursor->format($byHour ? 'Y-m-d H' : 'Y-m-d')] = 0;
            $byHour ? $cursor->addHour() : $cursor->addDay();
        }
        Sale::where('status', '!=', Sale::CANCELLED)->whereBetween('sold_at', [$from, $to])
            ->when($userId, fn ($q) => $q->where('user_id', $userId))
            ->get(['net', 'sold_at'])
            ->each(function (Sale $s) use (&$buckets, $byHour) {
                $key = $s->sold_at->copy()->timezone(self::TZ)->format($byHour ? 'Y-m-d H' : 'Y-m-d');
                if (array_key_exists($key, $buckets)) {
                    $buckets[$key] += $s->net;
                }
            });

        return array_values($buckets);
    }
}
