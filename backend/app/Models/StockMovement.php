<?php

namespace App\Models;

use App\Models\Concerns\BelongsToStore;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use LogicException;

/** Journal des mouvements : jamais modifié ni supprimé (opérations inverses seulement). */
class StockMovement extends Model
{
    use BelongsToStore;

    public const UPDATED_AT = null;

    protected $fillable = ['store_id', 'product_id', 'type', 'quantity', 'quantity_after', 'reason', 'user_id', 'sale_id'];

    protected function casts(): array
    {
        return ['quantity' => 'integer', 'quantity_after' => 'integer'];
    }

    protected static function booted(): void
    {
        static::updating(fn () => throw new LogicException('Un mouvement de stock ne se modifie pas.'));
        static::deleting(fn () => throw new LogicException('Un mouvement de stock ne se supprime pas.'));
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'product_id' => $this->product_id,
            'type' => $this->type,
            'quantity' => $this->quantity,
            'quantity_after' => $this->quantity_after,
            'reason' => $this->reason,
            'user' => $this->user ? ['id' => $this->user->id, 'name' => $this->user->name, 'phone' => $this->user->phone] : null,
            'sale_id' => $this->sale_id,
            'created_at' => $this->created_at?->toIso8601String(),
        ];
    }
}
