<?php

namespace App\Services;

use App\Models\Product;
use App\Models\StockMovement;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Toute variation de stock passe par ici et laisse une ligne au journal (qui, quand, motif). */
class StockService
{
    /**
     * @param  string  $type  in | out | adjust | track | untrack
     * @param  int|null  $quantity  in/out : quantité positive ; adjust/track : nouvelle quantité
     */
    public static function apply(Product $product, string $type, ?int $quantity, ?string $reason, ?int $userId): StockMovement
    {
        return DB::transaction(function () use ($product, $type, $quantity, $reason, $userId) {
            $product = Product::lockForUpdate()->findOrFail($product->id);
            $before = $product->stock_quantity;

            [$tracked, $after, $delta] = match ($type) {
                'in' => [true, self::tracked($product) + self::positive($quantity), $quantity],
                'out' => [true, self::tracked($product) - self::notAbove(self::positive($quantity), $before), -$quantity],
                'adjust' => [true, self::atLeastZero($quantity), self::atLeastZero($quantity) - self::tracked($product)],
                // Changement de mode explicite : on ne déduit jamais un stock des ventes passées.
                'track' => self::startTracking($product, $quantity),
                'untrack' => [false, null, 0],
            };

            $product->forceFill(['track_stock' => $tracked, 'stock_quantity' => $after])->save();

            return StockMovement::create([
                'store_id' => $product->store_id,
                'product_id' => $product->id,
                'type' => $type,
                'quantity' => $delta,
                'quantity_after' => $after,
                'reason' => $reason,
                'user_id' => $userId,
            ]);
        });
    }

    /** Stock initial à la création d'un article suivi. */
    public static function initial(Product $product, ?int $userId): void
    {
        if ($product->track_stock) {
            StockMovement::create([
                'store_id' => $product->store_id,
                'product_id' => $product->id,
                'type' => 'initial',
                'quantity' => $product->stock_quantity,
                'quantity_after' => $product->stock_quantity,
                'user_id' => $userId,
            ]);
        }
    }

    private static function startTracking(Product $product, ?int $quantity): array
    {
        if ($product->track_stock) {
            throw ValidationException::withMessages(['type' => 'Le stock de cet article est déjà suivi.']);
        }
        $q = self::atLeastZero($quantity);

        return [true, $q, $q];
    }

    private static function tracked(Product $product): int
    {
        if (! $product->track_stock) {
            throw ValidationException::withMessages(['type' => 'Le stock de cet article n’est pas suivi.']);
        }

        return (int) $product->stock_quantity;
    }

    private static function positive(?int $q): int
    {
        if ($q === null || $q < 1) {
            throw ValidationException::withMessages(['quantity' => 'Indiquez une quantité.']);
        }

        return $q;
    }

    private static function atLeastZero(?int $q): int
    {
        if ($q === null || $q < 0) {
            throw ValidationException::withMessages(['quantity' => 'Indiquez une quantité (0 ou plus).']);
        }

        return $q;
    }

    private static function notAbove(int $q, ?int $available): int
    {
        if ($q > (int) $available) {
            throw ValidationException::withMessages(['quantity' => "Il n'en reste que ".(int) $available.'.']);
        }

        return $q;
    }
}
