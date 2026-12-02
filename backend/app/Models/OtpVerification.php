<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;

/** Demande de vérification du numéro (WhatsApp inversé ou SMS). Code toujours haché. */
class OtpVerification extends Model
{
    use HasUuids;

    public const PENDING = 'pending';

    public const VERIFIED = 'verified';

    public const USED = 'used';

    public const EXPIRED = 'expired';

    protected $fillable = ['phone', 'channel', 'code_hash', 'status', 'attempts', 'device', 'wa_message_id', 'expires_at', 'verified_at', 'locale'];

    protected $hidden = ['code_hash'];

    protected function casts(): array
    {
        return ['device' => 'array', 'expires_at' => 'datetime', 'verified_at' => 'datetime', 'attempts' => 'integer'];
    }

    public function isExpired(): bool
    {
        return $this->status === self::PENDING && $this->expires_at->isPast();
    }

    /** Statut vu par l'app : une demande en attente dépassée est "expired". */
    public function publicStatus(): string
    {
        return $this->isExpired() ? self::EXPIRED : $this->status;
    }
}
