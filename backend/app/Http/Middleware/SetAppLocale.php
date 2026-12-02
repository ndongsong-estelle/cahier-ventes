<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\App;
use Symfony\Component\HttpFoundation\Response;

/**
 * Langue des réponses de l'API (messages, reçus, exports, nom du magasin créé) : celle de l'app,
 * envoyée dans X-App-Locale (fr ou en). Sans en-tête : français.
 */
class SetAppLocale
{
    public const LOCALES = ['fr', 'en'];

    public function handle(Request $request, Closure $next): Response
    {
        App::setLocale(self::fromRequest($request));

        return $next($request);
    }

    public static function fromRequest(Request $request): string
    {
        $locale = strtolower(substr((string) $request->header('X-App-Locale'), 0, 2));

        return in_array($locale, self::LOCALES, true) ? $locale : 'fr';
    }
}
