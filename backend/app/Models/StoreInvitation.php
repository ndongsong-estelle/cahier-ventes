<?php

namespace App\Models;

use App\Models\Concerns\BelongsToStore;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StoreInvitation extends Model
{
    use BelongsToStore;

    protected $fillable = ['store_id', 'phone', 'role', 'invited_by', 'expires_at', 'accepted_at', 'declined_at'];

    protected function casts(): array
    {
        return ['expires_at' => 'datetime', 'accepted_at' => 'datetime', 'declined_at' => 'datetime'];
    }

    public function store(): BelongsTo
    {
        return $this->belongsTo(Store::class);
    }

    public function scopePending(Builder $query): void
    {
        $query->whereNull('accepted_at')->whereNull('declined_at')->where('expires_at', '>', now());
    }

    public function toApi(): array
    {
        return [
            'id' => $this->id,
            'phone' => $this->phone,
            'role' => $this->role,
            'expires_at' => $this->expires_at->toIso8601String(),
            'store' => ['id' => $this->store_id, 'name' => $this->store?->name],
        ];
    }
}
