<?php

namespace App\Services;

use App\Models\Store;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** Supprime tout ce qui concerne un compte : lignes et fichiers, sans reste. */
class AccountDeleter
{
    /** Tables qui portent une colonne user_id à effacer avec le compte (les ventes restent au magasin). */
    public const TABLES = ['devices'];

    public static function delete(User $user): void
    {
        DB::transaction(function () use ($user) {
            foreach (self::TABLES as $table) {
                if (Schema::hasTable($table)) {
                    DB::table($table)->where('user_id', $user->id)->delete();
                }
            }
            foreach ($user->stores()->get() as $store) {
                $others = $store->users()->where('users.id', '!=', $user->id)->orderBy('store_user.id')->get();
                if ($others->isEmpty()) {
                    $store->delete();
                } elseif ($store->pivot->role === Store::OWNER && ! $others->contains(fn ($u) => $u->pivot->role === Store::OWNER)) {
                    // Le magasin continue : la personne la plus ancienne (gérant d'abord) devient propriétaire.
                    $next = $others->firstWhere('pivot.role', Store::MANAGER) ?? $others->first();
                    $store->users()->updateExistingPivot($next->id, ['role' => Store::OWNER]);
                }
            }
            $user->tokens()->delete();
            $user->delete();
        });
    }
}
