<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Store extends Model
{
    public const OWNER = 'OWNER';

    public const MANAGER = 'MANAGER';

    public const SELLER = 'SELLER';

    public const ROLES = [self::OWNER, self::MANAGER, self::SELLER];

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
            'name' => 'Mon magasin',
            'phone' => $user->phone,
            'plan' => 'essai',
            'plan_expires_at' => now()->addDays(30),
        ]);
        $store->users()->attach($user->id, ['role' => self::OWNER]);

        return $store;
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
        ];
    }
}
