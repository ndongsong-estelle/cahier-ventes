<?php

namespace App\Http\Controllers\Auth;

use App\Http\Controllers\Controller;
use App\Models\Store;
use App\Models\User;
use App\Services\AccountService;
use App\Services\DeviceRegistrar;
use App\Support\ApiError;
use App\Support\PhoneNumber;
use App\Support\VerificationConfig;
use App\Support\WeakPin;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    /** Mode sans vérification : le numéro a-t-il un compte, avec un code secret ? */
    public function check(Request $request): JsonResponse
    {
        $phone = $this->phone($request);
        if (! $phone) {
            return $this->invalidPhone();
        }
        $user = User::where('phone', $phone)->first();

        return response()->json([
            'exists' => $user !== null,
            'has_pin' => $user?->pin_hash !== null,
            'mode' => VerificationConfig::mode(),
        ]);
    }

    /** Création de compte en mode sans vérification : numéro + code secret (03-decisions, Compte). */
    public function register(Request $request): JsonResponse
    {
        if ($off = $this->verificationRequired()) {
            return $off;
        }
        $data = $request->validate([
            'phone' => 'required|string|max:20',
            'pin' => 'required|string',
        ] + DeviceRegistrar::rules());

        $phone = PhoneNumber::normalizeCameroon($data['phone']);
        if (! $phone) {
            return $this->invalidPhone();
        }
        if (WeakPin::isWeak($data['pin'])) {
            return $this->weakPin();
        }
        if (User::where('phone', $phone)->exists()) {
            return ApiError::make('phone_taken', 'Ce numéro a déjà un compte. Connectez-vous.', 409);
        }

        $user = DB::transaction(function () use ($phone, $data) {
            $user = User::create(['phone' => $phone, 'pin_hash' => Hash::make($data['pin'])]);
            Store::createFor($user);

            return $user;
        });
        $token = DeviceRegistrar::login($user, $data['device']);

        return response()->json(AccountService::payload($user, $token, true), 201);
    }

    public function login(Request $request): JsonResponse
    {
        if ($off = $this->verificationRequired()) {
            return $off;
        }
        $data = $request->validate([
            'phone' => 'required|string|max:20',
            'pin' => 'required|string|max:10',
        ] + DeviceRegistrar::rules());

        $phone = PhoneNumber::normalizeCameroon($data['phone']);
        $user = $phone ? User::where('phone', $phone)->first() : null;
        if (! $user) {
            return ApiError::make('unknown_phone', "Ce numéro n'a pas encore de compte.", 404);
        }
        if ($user->pin_hash === null) {
            return ApiError::make('no_pin', "Ce compte n'a pas de code secret. Contactez l'aide sur WhatsApp.", 409);
        }

        $check = self::checkPin($user, $data['pin']);
        if ($check) {
            return $check;
        }

        $token = DeviceRegistrar::login($user, $data['device']);

        return response()->json(AccountService::payload($user, $token));
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['ok' => true]);
    }

    public function changePin(Request $request): JsonResponse
    {
        $user = $request->user();
        // Premier code secret (passage en mode sans vérification) : pas de code actuel à donner.
        $data = $request->validate([
            'current_pin' => [$user->pin_hash === null ? 'nullable' : 'required', 'string', 'max:10'],
            'new_pin' => 'required|string',
        ]);

        if ($user->pin_hash !== null) {
            $check = self::checkPin($user, (string) $data['current_pin']);
            if ($check) {
                return $check;
            }
        }
        if (WeakPin::isWeak($data['new_pin'])) {
            return $this->weakPin();
        }

        $user->forceFill(['pin_hash' => Hash::make($data['new_pin']), 'pin_is_temporary' => false])->save();

        return response()->json($user->meApi());
    }

    /**
     * Vérifie le code secret. Null si bon. 5 erreurs : verrouillé 15 minutes (423).
     */
    public static function checkPin(User $user, string $pin): ?JsonResponse
    {
        if ($user->isLocked()) {
            return self::locked($user);
        }
        if (Hash::check($pin, $user->pin_hash)) {
            if ($user->failed_pin_attempts > 0) {
                $user->forceFill(['failed_pin_attempts' => 0, 'locked_until' => null])->save();
            }

            return null;
        }

        $attempts = $user->failed_pin_attempts + 1;
        if ($attempts >= config('pilote.pin_max_attempts')) {
            $user->forceFill([
                'failed_pin_attempts' => 0,
                'locked_until' => now()->addMinutes(config('pilote.pin_lock_minutes')),
            ])->save();

            return self::locked($user);
        }
        $user->forceFill(['failed_pin_attempts' => $attempts])->save();

        return response()->json([
            'code' => 'wrong_pin',
            'message' => __("Ce n'est pas le bon code secret."),
            'attempts_left' => config('pilote.pin_max_attempts') - $attempts,
        ], 422);
    }

    private static function locked(User $user): JsonResponse
    {
        $minutes = max(1, (int) ceil(now()->diffInSeconds($user->locked_until) / 60));

        return response()->json([
            'code' => 'locked',
            'message' => __("Trop d'essais. Réessayez dans :minutes minutes.", ['minutes' => $minutes]),
            'retry_after_minutes' => $minutes,
        ], 423);
    }

    private function verificationRequired(): ?JsonResponse
    {
        return VerificationConfig::unverifiedMode() ? null
            : ApiError::make('verification_required', 'Vérifiez votre numéro pour continuer.', 403);
    }

    private function phone(Request $request): ?string
    {
        $raw = $request->validate(['phone' => 'required|string|max:20'])['phone'];

        return PhoneNumber::normalizeCameroon($raw);
    }

    private function invalidPhone(): JsonResponse
    {
        return ApiError::make('invalid_phone', 'Ce numéro ne semble pas correct.', 422);
    }

    private function weakPin(): JsonResponse
    {
        return ApiError::make('weak_pin', 'Ce code est trop facile à deviner. Choisissez-en un autre.', 422);
    }
}
