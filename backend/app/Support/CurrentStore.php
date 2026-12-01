<?php

namespace App\Support;

use App\Models\Store;

/** Magasin et rôle de l'utilisateur pour la requête en cours (posés par le middleware "store"). */
class CurrentStore
{
    private static ?Store $store = null;

    private static ?string $role = null;

    public static function set(?Store $store, ?string $role): void
    {
        self::$store = $store;
        self::$role = $role;
    }

    public static function get(): ?Store
    {
        return self::$store;
    }

    public static function id(): ?int
    {
        return self::$store?->id;
    }

    public static function role(): ?string
    {
        return self::$role;
    }

    public static function can(string $permission): bool
    {
        return self::$role !== null && Permissions::allows(self::$role, $permission);
    }
}
