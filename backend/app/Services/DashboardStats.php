<?php

namespace App\Services;

use App\Models\Device;
use App\Models\Sale;
use App\Models\Store;
use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

/**
 * Chiffres du tableau d'admin, lus dans les tables métier : des nombres (ventes, articles, clients),
 * jamais les montants ni le détail des ventes d'un magasin.
 */
class DashboardStats
{
    public const TZ = 'Africa/Douala';

    public function __construct(private ?CarbonImmutable $now = null)
    {
        $this->now ??= CarbonImmutable::now(self::TZ);
    }

    private function startOfDay(int $daysAgo = 0): CarbonImmutable
    {
        return $this->now->timezone(self::TZ)->subDays($daysAgo)->startOfDay()->utc();
    }

    public function summary(): array
    {
        $active = fn (CarbonImmutable $since) => Sale::withoutGlobalScopes()->where('sold_at', '>=', $since)->distinct()->count('store_id');

        return [
            'stores' => Store::count(),
            'accounts' => User::count(),
            'active_today' => $active($this->startOfDay()),
            'active_7d' => $active($this->startOfDay(6)),
            'unverified' => User::whereNull('phone_verified_at')->count(),
        ];
    }

    public function rows(): array
    {
        $sales7 = $this->countBy('sales', $this->startOfDay(6));
        $salesAll = $this->countBy('sales');
        $products = $this->countBy('products');
        $customers = $this->countBy('customers');
        $lastSale = DB::table('sales')->select('store_id', DB::raw('max(sold_at) as last'))->groupBy('store_id')->pluck('last', 'store_id');

        return Store::with('users')->orderByDesc('id')->get()->map(function (Store $s) use ($sales7, $salesAll, $products, $customers, $lastSale) {
            $owner = $s->users->firstWhere('pivot.role', Store::OWNER);
            $last = $lastSale[$s->id] ?? null;

            return [
                'id' => $s->id,
                'owner_id' => $owner?->id,
                'store' => $s->name,
                'phone' => $owner?->phone,
                'verified' => $owner?->phone_verified_at !== null,
                'created' => $s->created_at->timezone(self::TZ)->format('d/m/Y'),
                'members' => $s->users->count(),
                'plan' => $s->subscriptionStatus(),
                'blocked' => $s->salesBlocked(),
                'sales_7d' => $sales7[$s->id] ?? 0,
                'sales_total' => $salesAll[$s->id] ?? 0,
                'products' => $products[$s->id] ?? 0,
                'customers' => $customers[$s->id] ?? 0,
                'last_sale' => $last ? CarbonImmutable::parse($last)->timezone(self::TZ)->format('d/m H:i') : null,
                'inactive' => $last === null || CarbonImmutable::parse($last)->lt($this->startOfDay(2)),
            ];
        })->all();
    }

    /** Fiche d'un compte : magasins, appareil, ventes par jour (nombre seulement) sur 21 jours. */
    public function account(User $u): array
    {
        $storeIds = $u->stores()->pluck('stores.id');
        $byDay = Sale::withoutGlobalScopes()->whereIn('store_id', $storeIds)->where('sold_at', '>=', $this->startOfDay(20))
            ->get(['sold_at'])->groupBy(fn ($s) => $s->sold_at->timezone(self::TZ)->format('d/m'))->map->count();
        $days = [];
        for ($i = 20; $i >= 0; $i--) {
            $d = $this->now->timezone(self::TZ)->subDays($i)->format('d/m');
            $days[] = ['day' => $d, 'sales' => $byDay[$d] ?? 0];
        }

        return [
            'sales_by_day' => $days,
            'device' => Device::where('user_id', $u->id)->orderByDesc('last_seen_at')->first(),
        ];
    }

    private function countBy(string $table, ?CarbonImmutable $since = null): array
    {
        return DB::table($table)
            ->when($since, fn ($q) => $q->where('sold_at', '>=', $since))
            ->select('store_id', DB::raw('count(*) as n'))->groupBy('store_id')->pluck('n', 'store_id')->all();
    }
}
