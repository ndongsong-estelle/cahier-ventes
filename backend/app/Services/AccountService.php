<?php

namespace App\Services;

use App\Models\Store;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class AccountService
{
    /**
     * Numéro vérifié : retrouve le compte ou le crée avec "Mon magasin" (OWNER), puis ouvre une session.
     *
     * @return array{token: string, user: User, created: bool}
     */
    public static function loginVerified(string $phone, array $device): array
    {
        return DB::transaction(function () use ($phone, $device) {
            $user = User::where('phone', $phone)->lockForUpdate()->first();
            $created = $user === null;
            if ($created) {
                $user = User::create(['phone' => $phone, 'phone_verified_at' => now()]);
                Store::createFor($user);
            } elseif ($user->phone_verified_at === null) {
                $user->forceFill(['phone_verified_at' => now()])->save();
            }
            $token = DeviceRegistrar::login($user, $device);

            return ['token' => $token, 'user' => $user->fresh(), 'created' => $created];
        });
    }

    /** Réponse commune après connexion. */
    public static function payload(User $user, string $token, bool $created = false): array
    {
        return ['token' => $token, 'created' => $created] + $user->meApi();
    }
}
