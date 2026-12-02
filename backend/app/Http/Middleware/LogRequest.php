<?php

namespace App\Http\Middleware;

use App\Support\Usage;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

/**
 * Une ligne par requête API dans le journal d'utilisation : route, statut, durée, utilisateur, magasin, version de l'app.
 * L'identifiant X-Request-Id revient dans la réponse : l'app l'affiche ou le joint à ses rapports d'erreur,
 * et il relie la ligne du journal à l'erreur détaillée de laravel.log.
 */
class LogRequest
{
    public function handle(Request $request, Closure $next): Response
    {
        $incoming = (string) $request->header('X-Request-Id');
        $id = Str::isUuid($incoming) ? $incoming : (string) Str::uuid();
        Usage::setRequestId($id);
        Log::shareContext(['rid' => $id]);
        $start = hrtime(true);

        $response = $next($request);
        $response->headers->set('X-Request-Id', $id);

        $status = $response->getStatusCode();
        Usage::event('http', [
            'method' => $request->method(),
            'route' => $request->route()?->uri() ?? $request->path(),
            'status' => $status,
            'ms' => (int) round((hrtime(true) - $start) / 1e6),
            'user' => $request->user()?->id,
            'store' => $request->attributes->get('store_id'),
            'app' => $this->header($request, 'X-App-Version'),
            'platform' => $this->header($request, 'X-Platform'),
            'lang' => $this->header($request, 'X-App-Locale'),
            'code' => $status >= 400 ? $this->errorCode($response) : null,
        ], $status >= 500 ? 'error' : ($status >= 400 ? 'notice' : 'info'));

        return $response;
    }

    private function header(Request $request, string $name): ?string
    {
        $value = $request->header($name);

        return $value ? Str::limit(preg_replace('/[^\w.\- +]/', '', $value), 40, '') : null;
    }

    /** Code d'erreur métier de la réponse JSON (wrong_pin, forbidden...), utile pour repérer un parcours qui coince. */
    private function errorCode(Response $response): ?string
    {
        $data = json_decode((string) $response->getContent(), true);

        return is_array($data) && is_string($data['code'] ?? null) ? Str::limit($data['code'], 40, '') : null;
    }
}
