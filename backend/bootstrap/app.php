<?php

use App\Http\Middleware\AddServerTime;
use App\Http\Middleware\LogRequest;
use App\Http\Middleware\ResolveStore;
use App\Http\Middleware\SetAppLocale;
use App\Http\Middleware\TouchDevice;
use App\Support\Usage;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->api(prepend: [LogRequest::class, SetAppLocale::class, AddServerTime::class]);
        $middleware->alias(['touch.device' => TouchDevice::class, 'store' => ResolveStore::class]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(fn (Request $request) => $request->is('api/*') || $request->expectsJson());
        // Chaque erreur de laravel.log dit qui, où et quelle requête (même identifiant que le journal d'utilisation).
        $exceptions->context(fn () => array_filter([
            'rid' => Usage::requestId(),
            'user' => auth()->id(),
            'url' => app()->runningInConsole() ? null : request()->method().' '.request()->path(),
        ]));
    })->create();
