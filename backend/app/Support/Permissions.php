<?php

namespace App\Support;

use App\Models\Store;

/** Droits par rôle (01 §6, 03 Produit). OWNER peut tout. */
class Permissions
{
    public const MAP = [
        Store::MANAGER => [
            'products.view', 'products.create', 'products.update', 'stock.adjust', 'purchase_price',
            'sales.view_all', 'sales.create', 'sales.cancel', 'payments.create',
            'customers.view', 'customers.create', 'customers.update', 'dashboard.store',
        ],
        Store::SELLER => [
            // Le vendeur crée un article depuis une vente et un client pour une vente à crédit.
            'products.view', 'products.create', 'sales.create', 'payments.create',
            'customers.view', 'customers.create',
        ],
    ];

    public const OWNER_ONLY = ['store.update', 'members.manage', 'margin', 'export'];

    public static function allows(string $role, string $permission): bool
    {
        return $role === Store::OWNER || in_array($permission, self::MAP[$role] ?? [], true);
    }

    /** Liste envoyée à l'app pour adapter les menus. */
    public static function for(string $role): array
    {
        if ($role === Store::OWNER) {
            $all = array_merge(self::MAP[Store::MANAGER], self::MAP[Store::SELLER], self::OWNER_ONLY);

            return array_values(array_unique($all));
        }

        return self::MAP[$role] ?? [];
    }
}
