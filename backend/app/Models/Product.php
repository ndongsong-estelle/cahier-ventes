<?php

namespace App\Models;

use App\Models\Concerns\BelongsToStore;
use App\Support\CurrentStore;
use App\Support\Media;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Article. Trois états de stock (01 §3) :
 * non suivi (track_stock=false, stock_quantity=NULL) · suivi > 0 · suivi à 0 = rupture.
 */
class Product extends Model
{
    use BelongsToStore;

    public $incrementing = false;

    protected $keyType = 'string';

    protected $fillable = [
        'id', 'store_id', 'name', 'photo_path', 'selling_price', 'track_stock', 'stock_quantity', 'purchase_price',
        'category_id', 'sku', 'description', 'low_stock_threshold', 'created_by', 'archived_at',
    ];

    protected function casts(): array
    {
        return [
            'selling_price' => 'integer',
            'track_stock' => 'boolean',
            'stock_quantity' => 'integer',
            'purchase_price' => 'integer',
            'low_stock_threshold' => 'integer',
            'archived_at' => 'datetime',
        ];
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class);
    }

    public function movements(): HasMany
    {
        return $this->hasMany(StockMovement::class);
    }

    /** untracked | out | low | ok */
    public function stockState(): string
    {
        if (! $this->track_stock) {
            return 'untracked';
        }
        if ($this->stock_quantity <= 0) {
            return 'out';
        }
        if ($this->low_stock_threshold !== null && $this->stock_quantity <= $this->low_stock_threshold) {
            return 'low';
        }

        return 'ok';
    }

    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'selling_price' => $this->selling_price,
            'track_stock' => $this->track_stock,
            'stock_quantity' => $this->stock_quantity,
            'stock_state' => $this->stockState(),
            'low_stock_threshold' => $this->low_stock_threshold,
            'category' => $this->category ? ['id' => $this->category->id, 'name' => $this->category->name] : null,
            'sku' => $this->sku,
            'description' => $this->description,
            'photo_url' => Media::url($this->photo_path),
            'archived' => $this->archived_at !== null,
            'updated_at' => $this->updated_at?->toIso8601String(),
        ] + (CurrentStore::can('purchase_price') ? ['purchase_price' => $this->purchase_price] : []);
    }
}
