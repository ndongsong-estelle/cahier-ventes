<?php

namespace App\Http\Middleware;

use App\Support\ApiError;
use App\Support\CurrentStore;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Pose le magasin courant de l'utilisateur ; une permission peut être exigée : store:sales.create */
class ResolveStore
{
    public function handle(Request $request, Closure $next, ?string $permission = null): Response
    {
        $store = $request->user()?->currentStore();
        if (! $store) {
            return ApiError::make('no_store', "Vous n'appartenez à aucun magasin.", 403);
        }
        CurrentStore::set($store, $store->pivot->role);
        $request->attributes->set('store_id', $store->id); // pour le journal des requêtes

        if ($permission !== null && ! CurrentStore::can($permission)) {
            return ApiError::make('forbidden', 'Votre rôle ne permet pas cette action.', 403);
        }

        try {
            return $next($request);
        } finally {
            CurrentStore::set(null, null);
        }
    }
}
