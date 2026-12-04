<?php

return [

    'pin_max_attempts' => 5,
    'pin_lock_minutes' => 15,

    'admin_email' => env('ADMIN_EMAIL'),
    'admin_password_hash' => env('ADMIN_PASSWORD_HASH'),
    'support_whatsapp' => env('SUPPORT_WHATSAPP'),

    // Vérification différée du numéro (mode sans vérification) : relance à partir de N ventes du magasin,
    // nouvelles ventes en attente de vérification à partir de M ventes. Vérification par message WhatsApp
    // envoyé au numéro d'aide, validée à la main dans /admin.
    'verify_remind_after' => (int) env('VERIFY_REMIND_AFTER', 30),
    'verify_block_after' => (int) env('VERIFY_BLOCK_AFTER', 50),

    // Site de présentation : lien de téléchargement de l'APK (bouton masqué tant qu'il est vide).
    'apk_url' => env('SELLAM_APK_URL'),
];
