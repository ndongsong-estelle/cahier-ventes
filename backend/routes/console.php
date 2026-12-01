<?php

use App\Models\OtpVerification;
use Illuminate\Support\Facades\Schedule;

// Cron du serveur : * * * * * php artisan schedule:run (voir DEPLOY.md).
// Les demandes de vérification expirées depuis plus d'un jour sont effacées chaque nuit.
Schedule::call(fn () => OtpVerification::where('expires_at', '<', now()->subDay())->delete())
    ->dailyAt('03:00')->timezone('Africa/Douala')->name('purge-verifications');
