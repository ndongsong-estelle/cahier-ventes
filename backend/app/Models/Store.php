<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

class Store extends Model
{
    public const OWNER = 'OWNER';

    public const MANAGER = 'MANAGER';

    public const SELLER = 'SELLER';

    public const ROLES = [self::OWNER, self::MANAGER, self::SELLER];

    /** Tables métier portant un store_id. */
    public const DATA_TABLES = ['products', 'categories', 'customers', 'sales', 'payments', 'stock_movements'];

    protected $fillable = ['name', 'phone', 'address', 'city', 'logo_path', 'plan', 'plan_expires_at', 'max_members'];

    protected function casts(): array
    {
        return ['plan_expires_at' => 'datetime', 'max_members' => 'integer', 'receipt_seq' => 'integer'];
    }

    public function users(): BelongsToMany
    {
        return $this->belongsToMany(User::class)->withPivot('role')->withTimestamps();
    }

    /** Magasin créé à la première inscription : "Mon magasin", essai de 30 jours. */
    public static function createFor(User $user): self
    {
        $store = static::create([
            'name' => __('Mon magasin'), // langue de l'app à la création du compte
            'phone' => $user->phone,
            'plan' => 'essai',
            'plan_expires_at' => now()->addDays(30),
        ]);
        $store->users()->attach($user->id, ['role' => self::OWNER]);

        return $store;
    }

    /** "Mon magasin" jamais utilisé : seul membre et aucune donnée métier. */
    public function isUnusedAutoStore(): bool
    {
        if ($this->users()->count() > 1) {
            return false;
        }
        foreach (self::DATA_TABLES as $table) {
            if (Schema::hasTable($table)
                && DB::table($table)->where('store_id', $this->id)->exists()) {
                return false;
            }
        }

        return true;
    }

    public const GRACE_DAYS = 7;

    /** trial | active | expired (abonnement géré à la main depuis /admin). */
    public function subscriptionStatus(): string
    {
        if ($this->plan === 'expiré' || ($this->plan_expires_at !== null && $this->plan_expires_at->isPast())) {
            return 'expired';
        }

        return $this->plan === 'actif' ? 'active' : 'trial';
    }

    public function graceUntil(): ?Carbon
    {
        if ($this->subscriptionStatus() !== 'expired') {
            return null;
        }
        $start = $this->plan_expires_at !== null && $this->plan_expires_at->isPast() ? $this->plan_expires_at : $this->updated_at;

        return $start->copy()->addDays(self::GRACE_DAYS);
    }

    /** Nouvelles ventes bloquées 7 jours après l'expiration ; consultation et dettes restent possibles. */
    public function salesBlocked(): bool
    {
        $grace = $this->graceUntil();

        return $grace !== null && $grace->isPast();
    }

    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'phone' => $this->phone,
            'address' => $this->address,
            'city' => $this->city,
            'has_logo' => $this->logo_path !== null,
            'plan' => $this->plan,
            'plan_expires_at' => $this->plan_expires_at?->toIso8601String(),
            'max_members' => $this->max_members,
            'subscription' => [
                'status' => $this->subscriptionStatus(),
                'expires_at' => $this->plan_expires_at?->toIso8601String(),
                'grace_until' => $this->graceUntil()?->toIso8601String(),
                'sales_blocked' => $this->salesBlocked(),
            ],
        ];
    }
}
