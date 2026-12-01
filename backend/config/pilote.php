<?php

return [

    'pin_max_attempts' => 5,
    'pin_lock_minutes' => 15,

    'admin_email' => env('ADMIN_EMAIL'),
    'admin_password_hash' => env('ADMIN_PASSWORD_HASH'),
    'support_whatsapp' => env('SUPPORT_WHATSAPP'),

    // Site de présentation : lien de téléchargement de l'APK (bouton masqué tant qu'il est vide).
    'apk_url' => env('SELLAM_APK_URL'),
];
