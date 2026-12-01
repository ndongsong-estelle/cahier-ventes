<?php

namespace App\Models;

use App\Support\Permissions;
use App\Support\VerificationConfig;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Laravel\Sanctum\HasApiTokens;

class User extends Authenticatable
{
    use HasApiTokens, HasFactory;

    protected $fillable = ['phone', 'name', 'shop_name', 'pin_hash', 'pin_is_temporary', 'phone_verified_at'];

    protected $hidden = ['pin_hash', 'notes', 'failed_pin_attempts', 'locked_until'];

    protected function casts(): array
    {
        return [
            'pin_is_temporary' => 'boolean',
            'phone_verified_at' => 'datetime',
            'locked_until' => 'datetime',
            'failed_pin_attempts' => 'integer',
        ];
    }

    public function devices(): HasMany
    {
        return $this->hasMany(Device::class);
    }

    public function stores(): BelongsToMany
    {
        return $this->belongsToMany(Store::class)->withPivot('role')->withTimestamps()->orderBy('store_user.id');
    }

    /** Le MVP utilise le premier magasin de l'utilisateur, sans sélecteur. */
    public function currentStore(): ?Store
    {
        return $this->stores()->first();
    }

    public function roleIn(Store $store): ?string
    {
        return $this->stores()->whereKey($store->id)->first()?->pivot->role;
    }

    public function getAuthPassword(): string
    {
        return (string) $this->pin_hash;
    }

    public function isLocked(): bool
    {
        return $this->locked_until !== null && $this->locked_until->isFuture();
    }

    /** Ce que l'app reçoit : jamais le code, ni les notes d'Estha. */
    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'phone' => $this->phone,
            'name' => $this->name,
            'phone_verified' => $this->phone_verified_at !== null,
            'has_pin' => $this->pin_hash !== null,
        ];
    }

    /** /api/me : utilisateur, magasin courant, rôle, et ce que l'app doit demander. */
    public function meApi(): array
    {
        $store = $this->currentStore();

        return [
            'user' => $this->toApi(),
            'store' => $store?->toApi(),
            'role' => $store?->pivot->role,
            'permissions' => $store ? Permissions::for($store->pivot->role) : [],
            'pending_invitations' => StoreInvitation::withoutGlobalScope('store')->pending()->where('phone', $this->phone)->count(),
            'must_change_pin' => $this->pin_is_temporary,
            // Mode sans vérification et pas encore de code secret : l'app le demande une fois.
            'needs_pin' => VerificationConfig::unverifiedMode() && $this->pin_hash === null,
        ];
    }
}
