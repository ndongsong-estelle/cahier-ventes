<?php

namespace App\Http\Controllers;

use App\Models\ClientError;
use App\Support\Usage;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;

/**
 * Rapports d'erreur de l'app, envoyés par lots dès que le réseau revient.
 * Route publique (une erreur peut arriver avant la connexion), limitée par IP ; l'utilisateur est rattaché si le
 * jeton est valide. L'app n'envoie ni montant ni nom de client : message, pile d'appels, écran, version.
 */
class ClientErrorController extends Controller
{
    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'errors' => 'required|array|min:1|max:20',
            'errors.*.id' => 'required|uuid',
            'errors.*.kind' => 'required|in:flutter,async,api',
            'errors.*.message' => 'required|string',
            'errors.*.stack' => 'nullable|string',
            'errors.*.screen' => 'nullable|string',
            'errors.*.breadcrumbs' => 'nullable|array|max:20',
            'errors.*.breadcrumbs.*' => 'string',
            'errors.*.request_id' => 'nullable|uuid',
            'errors.*.occurred_at' => 'required|date',
            'app_version' => 'nullable|string',
            'platform' => 'nullable|string',
            'locale' => 'nullable|string',
            'device_id' => 'nullable|string',
        ]);

        $user = $request->user('sanctum');
        $storeId = $user?->currentStore()?->id;
        $rows = collect($data['errors'])->map(function (array $e) use ($data, $user, $storeId) {
            $message = Str::limit($e['message'], 497);
            $stack = isset($e['stack']) ? Str::limit($e['stack'], 8000) : null;
            $occurred = Carbon::parse($e['occurred_at']);

            return [
                'id' => $e['id'],
                'user_id' => $user?->id,
                'store_id' => $storeId,
                'device_id' => isset($data['device_id']) ? Str::limit($data['device_id'], 64, '') : null,
                'kind' => $e['kind'],
                'message' => $message,
                'stack' => $stack,
                'screen' => isset($e['screen']) ? Str::limit($e['screen'], 120, '') : null,
                'breadcrumbs' => isset($e['breadcrumbs']) ? json_encode(array_map(fn ($b) => Str::limit($b, 120, ''), $e['breadcrumbs'])) : null,
                'request_id' => $e['request_id'] ?? null,
                'app_version' => isset($data['app_version']) ? Str::limit($data['app_version'], 40, '') : null,
                'platform' => isset($data['platform']) ? Str::limit($data['platform'], 40, '') : null,
                'locale' => isset($data['locale']) ? Str::limit($data['locale'], 5, '') : null,
                'fingerprint' => self::fingerprint($e['kind'], $message, $stack),
                // Horloge du téléphone parfois fausse : jamais dans le futur.
                'occurred_at' => $occurred->isFuture() ? now() : $occurred,
                'created_at' => now(),
            ];
        });

        $inserted = ClientError::insertOrIgnore($rows->all());
        foreach ($rows as $row) {
            Usage::event('client.error', [
                'id' => $row['id'],
                'kind' => $row['kind'],
                'fingerprint' => $row['fingerprint'],
                'screen' => $row['screen'],
                'user' => $row['user_id'],
                'app' => $row['app_version'],
                'client_rid' => $row['request_id'],
            ], 'warning');
        }

        return response()->json(['received' => $rows->count(), 'new' => $inserted], 202);
    }

    /**
     * Même erreur = même empreinte, malgré les nombres et identifiants qui changent d'une fois à l'autre :
     * type + message sans chiffres + premier appel de l'app dans la pile.
     */
    public static function fingerprint(string $kind, string $message, ?string $stack): string
    {
        $normalized = preg_replace('/[0-9a-f]{8}-[0-9a-f-]{27}|\d+/i', '#', $message);
        $frame = collect(explode("\n", (string) $stack))->first(fn ($l) => str_contains($l, 'package:sellam_now/')) ?? '';
        $frame = preg_replace('/:\d+(:\d+)?\)?\s*$/', '', preg_replace('/^#\d+\s+/', '', trim($frame)));

        return sha1($kind.'|'.$normalized.'|'.$frame);
    }
}
