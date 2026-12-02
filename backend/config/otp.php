<?php

return [
    // log (dev) | smsto | orange ... : le fournisseur se change ici sans toucher au reste
    'driver' => env('SMS_DRIVER', 'log'),

    // Canaux de vérification (valeurs par défaut ; /admin les change à chaud via la table settings).
    'whatsapp_enabled' => (bool) env('OTP_WHATSAPP_ENABLED', false),
    'sms_enabled' => (bool) env('OTP_SMS_ENABLED', false),

    // log = développement et tests (codes dans laravel.log, simulation du webhook) ; meta = production.
    // log est refusé en production.
    'otp_driver' => env('OTP_DRIVER', 'log'),

    'whatsapp' => [
        'business_number' => env('WHATSAPP_BUSINESS_NUMBER', '237600000000'),
        'app_secret' => env('WHATSAPP_APP_SECRET'),
        'verify_token' => env('WHATSAPP_VERIFY_TOKEN'),
        // Réponse automatique à l'utilisateur (facultative : sans ces deux valeurs, la vérification marche sans réponse).
        'access_token' => env('WHATSAPP_ACCESS_TOKEN'),
        'phone_number_id' => env('WHATSAPP_PHONE_NUMBER_ID'),
        'graph_version' => env('WHATSAPP_GRAPH_VERSION', 'v23.0'),
        'poll_seconds' => 2,
    ],

    'length' => 6,
    'ttl' => 600,              // validité d'une demande de vérification (10 min)              // validité du code en secondes
    'max_attempts' => 5,       // essais avant invalidation du code
    'resend_cooldown' => 60,   // délai minimum entre deux envois

    // Hash de 11 caractères pour l'auto-remplissage Android (SMS Retriever)
    'android_app_hash' => env('ANDROID_SMS_APP_HASH'),

    'smsto' => [
        'api_key' => env('SMSTO_API_KEY'),
        'sender_id' => env('SMSTO_SENDER_ID', 'MaBoutique'),
    ],
];
