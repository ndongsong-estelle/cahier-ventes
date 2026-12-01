<?php

namespace App\Models\Concerns;

use App\Support\CurrentStore;
use Illuminate\Database\Eloquent\Builder;

/**
 * Filtre global : dans une requête de l'app, un modèle "du magasin" n'est lisible que dans le magasin courant
 * (celui auquel l'utilisateur appartient, résolu par le middleware "store").
 */
trait BelongsToStore
{
    public static function bootBelongsToStore(): void
    {
        static::addGlobalScope('store', function (Builder $query) {
            if (CurrentStore::id() !== null) {
                $query->where($query->getModel()->getTable().'.store_id', CurrentStore::id());
            }
        });

        static::creating(function ($model) {
            if ($model->store_id === null && CurrentStore::id() !== null) {
                $model->store_id = CurrentStore::id();
            }
        });
    }
}
