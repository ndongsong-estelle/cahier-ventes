<?php

namespace App\Models;

use App\Models\Concerns\BelongsToStore;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use LogicException;

/** Paiement (montant > 0) ou remboursement (montant < 0). Jamais modifié ni supprimé. */
class Payment extends Model
{
    use BelongsToStore;

    public const METHODS = ['cash', 'orange_money', 'mtn_momo', 'transfer', 'other'];

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = ['id', 'store_id', 'sale_id', 'customer_id', 'amount', 'method', 'kind', 'reason', 'group_id', 'user_id', 'paid_at'];

    protected function casts(): array
    {
        return ['amount' => 'integer', 'paid_at' => 'datetime'];
    }

    protected static function booted(): void
    {
        static::updating(fn () => throw new LogicException('Un paiement ne se modifie pas.'));
        static::deleting(fn () => throw new LogicException('Un paiement ne se supprime pas.'));
    }

    public function sale(): BelongsTo
    {
        return $this->belongsTo(Sale::class);
    }

    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'sale_id' => $this->sale_id,
            'amount' => $this->amount,
            'method' => $this->method,
            'kind' => $this->kind,
            'reason' => $this->reason,
            'group_id' => $this->group_id,
            'paid_at' => $this->paid_at->toIso8601String(),
        ];
    }
}
