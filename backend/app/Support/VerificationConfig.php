<?php

namespace App\Support;

use App\Models\Setting;

/** Canaux de vérification actifs : table settings d'abord, .env ensuite. */
class VerificationConfig
{
    public static function whatsapp(): bool
    {
        return Setting::bool('whatsapp_enabled', (bool) config('otp.whatsapp_enabled'));
    }

    public static function sms(): bool
    {
        return Setting::bool('sms_enabled', (bool) config('otp.sms_enabled'));
    }

    /** whatsapp | sms | both | none (none = mode sans vérification, avec code secret). */
    public static function mode(): string
    {
        return match ([self::whatsapp(), self::sms()]) {
            [true, true] => 'both',
            [true, false] => 'whatsapp',
            [false, true] => 'sms',
            default => 'none',
        };
    }

    public static function unverifiedMode(): bool
    {
        return self::mode() === 'none';
    }

    /** Pilote log : interdit en production. */
    public static function logDriver(): bool
    {
        return config('otp.otp_driver') === 'log' && ! app()->isProduction();
    }
}
