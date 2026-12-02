<?php

namespace App\Providers;

use App\Sms\LogSmsSender;
use App\Sms\SmsSender;
use App\Sms\SmsToSender;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        $this->app->bind(SmsSender::class, fn () => match (config('otp.driver')) {
            'smsto' => new SmsToSender,
            default => new LogSmsSender,
        });
    }

    public function boot(): void
    {
        RateLimiter::for('public', fn (Request $request) => Limit::perMinute(10)->by('ip:'.$request->ip()));
        RateLimiter::for('user', fn (Request $request) => Limit::perMinute(120)->by('user:'.$request->user()?->id));

        // Protège le crédit SMS : par numéro, par IP, et plafond global journalier
        RateLimiter::for('otp-send', fn (Request $request) => [
            Limit::perHour(5)->by('phone:'.preg_replace('/\D+/', '', (string) $request->input('phone'))),
            Limit::perHour(10)->by('ip:'.$request->ip()),
            Limit::perDay(500)->by('global-otp'),
        ]);
        // L'app interroge le statut toutes les 2 s pendant 10 min au plus.
        RateLimiter::for('client-errors', fn (Request $request) => Limit::perMinute(20)->by('ip:'.$request->ip()));
        RateLimiter::for('otp-poll', fn (Request $request) => Limit::perMinute(60)->by('ip:'.$request->ip()));
        RateLimiter::for('otp-verify', fn (Request $request) => Limit::perMinute(10)->by($request->ip()));
    }
}
