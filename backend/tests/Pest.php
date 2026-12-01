<?php

use App\Models\Store;
use App\Models\User;
use App\Services\DeviceRegistrar;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Tests\TestCase;

pest()->extend(TestCase::class)->use(RefreshDatabase::class)->in('Feature');

function device(?string $id = null): array
{
    return ['id' => $id ?? (string) Str::uuid(), 'app_version' => '1.0.0', 'android_version' => '13', 'model' => 'Tecno Spark'];
}

/** Crée un compte (avec "Mon magasin", OWNER) et renvoie [user, token, store]. */
function account(?string $deviceId = null): array
{
    $user = User::factory()->create();
    $store = Store::createFor($user);
    $token = DeviceRegistrar::login($user, device($deviceId));

    return [$user, $token, $store];
}

/** Ajoute un membre au magasin avec ce rôle et renvoie [user, token]. */
function member(Store $store, string $role): array
{
    $user = User::factory()->create();
    $store->users()->attach($user->id, ['role' => $role]);

    return [$user, DeviceRegistrar::login($user, device())];
}

/** Requête authentifiée avec ce token (oublie l'utilisateur de la requête précédente). */
function api($test, string $token)
{
    app('auth')->forgetGuards();

    return $test->withToken($token);
}
