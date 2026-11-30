<?php

namespace App\Services;

use App\Models\Device;
use App\Models\User;

class DeviceRegistrar
{
    public static function rules(): array
    {
        return [
            'device' => 'required|array',
            'device.id' => 'required|uuid',
            // Infos techniques : jamais bloquantes, coupées à la taille de la colonne à l'enregistrement.
            'device.app_version' => 'nullable|string|max:500',
            'device.android_version' => 'nullable|string|max:500',
            'device.model' => 'nullable|string|max:500',
        ];
    }

    /** Enregistre le téléphone et ouvre une session : les autres sessions sont fermées. */
    public static function login(User $user, array $device): string
    {
        $now = now();
        $row = Device::find($device['id']) ?? new Device(['id' => $device['id'], 'first_seen_at' => $now]);
        $row->fill([
            'user_id' => $user->id,
            'app_version' => self::cut($device['app_version'] ?? null, 30),
            'android_version' => self::cut($device['android_version'] ?? null, 30),
            'device_model' => self::cut($device['model'] ?? null, 100),
            'last_seen_at' => $now,
        ])->save();

        $user->tokens()->delete();

        return $user->createToken($device['id'])->plainTextToken;
    }

    private static function cut(?string $value, int $max): ?string
    {
        return $value === null ? null : mb_substr(trim($value), 0, $max);
    }
}
