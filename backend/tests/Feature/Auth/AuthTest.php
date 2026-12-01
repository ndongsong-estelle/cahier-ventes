<?php

use App\Models\Device;
use App\Models\Setting;
use App\Models\Store;
use App\Models\User;
use App\Services\DeviceRegistrar;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\PersonalAccessToken;

function registerPayload(array $over = []): array
{
    return array_merge([
        'phone' => '6 90 12 34 56',
        'pin' => '4826',
        'device' => device(),
    ], $over);
}

it('mode sans vérification : crée le compte, "Mon magasin" et le rôle OWNER', function () {
    $res = $this->postJson('/api/auth/register', registerPayload())
        ->assertCreated()
        ->assertJsonStructure(['token', 'user' => ['id', 'phone'], 'store' => ['id', 'name'], 'role', 'server_time']);

    expect($res->json('user.phone'))->toBe('+237690123456')
        ->and($res->json('user'))->not->toHaveKey('pin_hash')
        ->and($res->json('user.phone_verified'))->toBeFalse();
    expect(Device::count())->toBe(1);
    $this->withToken($res->json('token'))->getJson('/api/me')->assertOk()
        ->assertJsonPath('store.name', 'Mon magasin')
        ->assertJsonPath('store.plan', 'essai')
        ->assertJsonPath('role', 'OWNER');
    expect(Store::first()->plan_expires_at->diffInDays(now(), true))->toBeGreaterThan(29);
});

it('accepte une version Android trop longue et la coupe', function () {
    $device = ['android_version' => str_repeat('TP1A.220624.014 release-keys ', 3)] + device();
    $this->postJson('/api/auth/register', registerPayload(['device' => $device]))->assertCreated();

    expect(mb_strlen(Device::first()->android_version))->toBe(30);
});

it('refuse un code faible et un numéro déjà pris', function () {
    $this->postJson('/api/auth/register', registerPayload(['pin' => '1234']))
        ->assertStatus(422)->assertJsonPath('code', 'weak_pin');
    $this->postJson('/api/auth/register', registerPayload())->assertCreated();
    $this->postJson('/api/auth/register', registerPayload(['device' => device()]))
        ->assertStatus(409)->assertJsonPath('code', 'phone_taken');
});

it('dit si le numéro existe et dans quel mode on est', function () {
    $this->postJson('/api/auth/check', ['phone' => '690123456'])
        ->assertOk()->assertJson(['exists' => false, 'has_pin' => false, 'mode' => 'none']);
    $this->postJson('/api/auth/register', registerPayload());
    $this->postJson('/api/auth/check', ['phone' => '+237 690 12 34 56'])
        ->assertJson(['exists' => true]);
    $this->postJson('/api/auth/check', ['phone' => '12345'])->assertStatus(422);
});

it('se connecte et révoque le token de l’ancien téléphone', function () {
    $first = $this->postJson('/api/auth/register', registerPayload())->json('token');

    $res = $this->postJson('/api/auth/login', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])
        ->assertOk()->assertJson(['must_change_pin' => false]);

    expect(PersonalAccessToken::count())->toBe(1)->and(Store::count())->toBe(1);
    $this->app['auth']->forgetGuards();
    $this->withToken($first)->getJson('/api/me')->assertUnauthorized();
    $this->app['auth']->forgetGuards();
    $this->withToken($res->json('token'))->getJson('/api/me')->assertOk();
});

it('verrouille 15 minutes après 5 mauvais codes', function () {
    $this->postJson('/api/auth/register', registerPayload());
    $bad = ['phone' => '690123456', 'pin' => '9999', 'device' => device()];

    foreach (range(1, 4) as $i) {
        $this->postJson('/api/auth/login', $bad)->assertStatus(422)->assertJsonPath('attempts_left', 5 - $i);
    }
    $this->postJson('/api/auth/login', $bad)->assertStatus(423)->assertJsonPath('code', 'locked');
    // Même le bon code est refusé pendant le verrouillage
    $this->postJson('/api/auth/login', ['pin' => '4826'] + $bad)->assertStatus(423);

    $this->travel(16)->minutes();
    $this->postJson('/api/auth/login', ['pin' => '4826'] + $bad)->assertOk();
});

it('refuse création et connexion par code secret quand un canal de vérification est actif', function () {
    $this->postJson('/api/auth/register', registerPayload())->assertCreated();
    Setting::put('sms_enabled', true);
    $this->postJson('/api/auth/register', registerPayload(['phone' => '690000001']))
        ->assertStatus(403)->assertJsonPath('code', 'verification_required');
    $this->postJson('/api/auth/login', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])
        ->assertStatus(403);
});

it('mode sans vérification : un compte sans code secret choisit son code une fois', function () {
    $user = User::factory()->create(['pin_hash' => null]);
    Store::createFor($user);
    $token = DeviceRegistrar::login($user, device());

    $this->withToken($token)->getJson('/api/me')->assertJsonPath('needs_pin', true);
    $this->withToken($token)->postJson('/api/auth/pin', ['new_pin' => '7391'])->assertOk()
        ->assertJsonPath('needs_pin', false);

    // Sur un nouvel appareil sans code : passer par le support.
    $other = User::factory()->create(['pin_hash' => null]);
    $this->postJson('/api/auth/login', ['phone' => $other->phone, 'pin' => '7391', 'device' => device()])
        ->assertStatus(409)->assertJsonPath('code', 'no_pin');
});

it('le nom de l’utilisateur se modifie', function () {
    [, $token] = account();
    $this->withToken($token)->patchJson('/api/me', ['name' => 'Brigitte'])
        ->assertOk()->assertJsonPath('user.name', 'Brigitte');
});

it('change le code secret', function () {
    [$user, $token] = account();
    $this->withToken($token)->postJson('/api/auth/pin', ['current_pin' => '4826', 'new_pin' => '1111'])
        ->assertStatus(422);
    $this->withToken($token)->postJson('/api/auth/pin', ['current_pin' => '0000', 'new_pin' => '7391'])
        ->assertStatus(422)->assertJsonPath('code', 'wrong_pin');
    $this->withToken($token)->postJson('/api/auth/pin', ['current_pin' => '4826', 'new_pin' => '7391'])
        ->assertOk();
});

it('se déconnecte', function () {
    [, $token] = account();
    $this->withToken($token)->postJson('/api/auth/logout')->assertOk();
    $this->app['auth']->forgetGuards();
    $this->withToken($token)->getJson('/api/me')->assertUnauthorized();
});

it('supprime complètement le compte', function () {
    Storage::fake('backups');
    [$user, $token] = account();
    Storage::disk('backups')->put("{$user->id}/x.json", '{}');

    $this->withToken($token)->deleteJson('/api/me', ['pin' => '0000'])->assertStatus(422);
    $this->withToken($token)->deleteJson('/api/me', ['pin' => '4826'])->assertOk()->assertJson(['deleted' => true]);

    expect(User::count())->toBe(0)
        ->and(Device::count())->toBe(0)
        ->and(PersonalAccessToken::count())->toBe(0);
    Storage::disk('backups')->assertMissing("{$user->id}");
});

it('met à jour last_seen_at du téléphone', function () {
    [$user, $token] = account();
    $this->travel(10)->minutes();
    $this->withToken($token)->getJson('/api/me')->assertOk();
    expect($user->devices()->first()->last_seen_at->diffInSeconds(now()))->toBeLessThan(5);
});
