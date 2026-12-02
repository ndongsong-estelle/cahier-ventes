<?php

namespace App\Support;

use Illuminate\Http\JsonResponse;

/**
 * Erreur lisible par l'app : un code stable + une phrase courte, en français ou en anglais selon l'app
 * (X-App-Locale ; traductions dans lang/en.json, la phrase française sert de clé).
 */
class ApiError
{
    public static function make(string $code, string $message, int $status): JsonResponse
    {
        return response()->json(['code' => $code, 'message' => __($message)], $status);
    }
}
