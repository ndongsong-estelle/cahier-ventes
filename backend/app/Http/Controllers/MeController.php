<?php

namespace App\Http\Controllers;

use App\Http\Controllers\Auth\AuthController;
use App\Services\AccountDeleter;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class MeController extends Controller
{
    public function show(Request $request): JsonResponse
    {
        $user = $request->user();

        return response()->json($user->meApi());
    }

    public function update(Request $request): JsonResponse
    {
        $data = $request->validate(['name' => 'required|string|min:2|max:60']);
        $user = $request->user();
        $user->update(['name' => trim($data['name'])]);

        return response()->json($user->meApi());
    }

    public function destroy(Request $request): JsonResponse
    {
        $user = $request->user();
        $data = $request->validate(['pin' => [$user->pin_hash === null ? 'nullable' : 'required', 'string', 'max:10']]);

        if ($user->pin_hash !== null) {
            $check = AuthController::checkPin($user, (string) $data['pin']);
            if ($check) {
                return $check;
            }
        }
        AccountDeleter::delete($user);

        return response()->json(['deleted' => true]);
    }
}
