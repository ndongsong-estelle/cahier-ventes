<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SaleItem extends Model
{
    public $timestamps = false;

    protected $fillable = ['sale_id', 'product_id', 'name', 'unit_price', 'purchase_price', 'quantity', 'total'];

    protected function casts(): array
    {
        return ['unit_price' => 'integer', 'purchase_price' => 'integer', 'quantity' => 'integer', 'total' => 'integer'];
    }
}
