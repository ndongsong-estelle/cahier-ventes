<?php

namespace App\Models;

use App\Models\Concerns\BelongsToStore;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use LogicException;

/** Vente : lignes (prix copié), remise, paiements, statut calculé par le serveur (01 §7). */
class Sale extends Model
{
    use BelongsToStore;

    public const PAID = 'PAID';

    public const PARTIALLY_PAID = 'PARTIALLY_PAID';

    public const UNPAID = 'UNPAID';

    public const CANCELLED = 'CANCELLED';

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = [
        'id', 'store_id', 'number', 'user_id', 'customer_id', 'gross', 'discount_type', 'discount_value',
        'discount', 'net', 'status', 'credit', 'sold_at', 'cancelled_at', 'cancelled_by', 'cancel_reason',
    ];

    protected function casts(): array
    {
        return [
            'gross' => 'integer', 'discount_value' => 'integer', 'discount' => 'integer', 'net' => 'integer',
            'sold_at' => 'datetime', 'cancelled_at' => 'datetime', 'credit' => 'boolean',
        ];
    }

    protected static function booted(): void
    {
        static::deleting(fn () => throw new LogicException('Une vente ne se supprime pas : on l’annule.'));
    }

    public function items(): HasMany
    {
        return $this->hasMany(SaleItem::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class)->orderBy('paid_at')->orderBy('created_at');
    }

    public function customer(): BelongsTo
    {
        return $this->belongsTo(Customer::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function paid(): int
    {
        return (int) $this->payments()->sum('amount');
    }

    /** Reste à payer (0 pour une vente annulée). */
    public function remaining(): int
    {
        return $this->status === self::CANCELLED ? 0 : max(0, $this->net - $this->paid());
    }

    /** PAID si reste = 0 ; PARTIALLY_PAID si payé > 0 et reste > 0 ; UNPAID si aucun paiement. */
    public static function statusFor(int $net, int $paid): string
    {
        if ($net - $paid <= 0) {
            return self::PAID;
        }

        return $paid > 0 ? self::PARTIALLY_PAID : self::UNPAID;
    }

    public function refreshStatus(): void
    {
        if ($this->status !== self::CANCELLED) {
            $this->forceFill(['status' => self::statusFor($this->net, $this->paid())])->save();
        }
    }

    public function toApi(): array
    {
        $this->loadMissing(['items', 'payments', 'customer', 'user']);
        $paid = (int) $this->payments->sum('amount');

        return [
            'id' => $this->id,
            'number' => $this->number,
            'status' => $this->status,
            'gross' => $this->gross,
            'discount_type' => $this->discount_type,
            'discount_value' => $this->discount_value,
            'discount' => $this->discount,
            'net' => $this->net,
            'paid' => $paid,
            'remaining' => $this->status === self::CANCELLED ? 0 : max(0, $this->net - $paid),
            'customer' => $this->customer?->brief(),
            'seller' => $this->user ? ['id' => $this->user->id, 'name' => $this->user->name, 'phone' => $this->user->phone] : null,
            'items' => $this->items->map(fn (SaleItem $i) => [
                'product_id' => $i->product_id, 'name' => $i->name, 'unit_price' => $i->unit_price,
                'quantity' => $i->quantity, 'total' => $i->total,
            ])->values(),
            'payments' => $this->payments->map->toApi()->values(),
            'sold_at' => $this->sold_at->toIso8601String(),
            'cancelled' => $this->cancelled_at ? [
                'at' => $this->cancelled_at->toIso8601String(), 'reason' => $this->cancel_reason, 'by' => $this->cancelled_by,
            ] : null,
        ];
    }
}
