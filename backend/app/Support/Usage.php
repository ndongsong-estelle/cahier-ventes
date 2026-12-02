<?php

namespace App\Support;

use Illuminate\Support\Facades\Log;

/** Journal d'utilisation (storage/logs/usage-AAAA-MM-JJ.log, JSON, 30 jours). */
class Usage
{
    private static ?string $requestId = null;

    public static function requestId(): ?string
    {
        return self::$requestId;
    }

    public static function setRequestId(?string $id): void
    {
        self::$requestId = $id;
    }

    /** Un événement métier ou technique : "otp.whatsapp.init", "client.error"... */
    public static function event(string $name, array $context = [], string $level = 'info'): void
    {
        Log::channel('usage')->log($level, $name, array_filter(
            ['rid' => self::$requestId] + $context,
            fn ($v) => $v !== null,
        ));
    }

    /** Numéro masqué pour les journaux : +23769****456 (assez pour retrouver une demande, pas pour démarcher). */
    public static function maskPhone(?string $phone): ?string
    {
        if (! $phone) {
            return null;
        }

        return strlen($phone) > 8 ? substr($phone, 0, 6).str_repeat('*', strlen($phone) - 9).substr($phone, -3) : '***';
    }
}
