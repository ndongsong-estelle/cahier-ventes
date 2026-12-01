<?php

use App\Models\Store;
use App\Models\StoreInvitation;
use App\Models\User;
use App\Services\DeviceRegistrar;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;

it('le magasin créé automatiquement se modifie sans toucher au reste', function () {
    [, $token] = account();
    api($this, $token)->getJson('/api/stores/current')->assertOk()
        ->assertJsonPath('store.name', 'Mon magasin')
        ->assertJsonPath('role', 'OWNER');

    api($this, $token)->putJson('/api/stores/current', [
        'name' => 'Chez Awa', 'phone' => '6 77 88 99 00', 'address' => 'Marché Mokolo', 'city' => 'Yaoundé',
    ])->assertOk()->assertJson(['store' => [
        'name' => 'Chez Awa', 'phone' => '+237677889900', 'address' => 'Marché Mokolo', 'city' => 'Yaoundé',
    ]]);
    api($this, $token)->putJson('/api/stores/current', ['phone' => '123'])->assertStatus(422);
});

it('le logo est privé, contrôlé et servi par URL signée', function () {
    Storage::fake('media');
    [, $token, $store] = account();
    api($this, $token)->postJson('/api/stores/current/logo', ['logo' => UploadedFile::fake()->create('x.pdf', 10, 'application/pdf')])
        ->assertStatus(422);
    api($this, $token)->postJson('/api/stores/current/logo', ['logo' => UploadedFile::fake()->image('logo.png')->size(4000)])
        ->assertStatus(422);

    $url = api($this, $token)->postJson('/api/stores/current/logo', ['logo' => UploadedFile::fake()->image('logo.png')])
        ->assertOk()->json('store.logo_url');
    $path = $store->fresh()->logo_path;
    expect($path)->toStartWith("stores/{$store->id}/")->not->toContain('logo.png');
    Storage::disk('media')->assertExists($path);

    $this->get($url)->assertOk();
    $this->get('/api/media/'.$path)->assertForbidden();
});

it('invitation : OWNER invite, la personne se connecte avec ce numéro et accepte', function () {
    [, $owner, $store] = account();
    api($this, $owner)->postJson('/api/stores/current/invitations', ['phone' => '699 00 00 01', 'role' => 'SELLER'])
        ->assertCreated()->assertJsonPath('invitation.phone', '+237699000001');

    // Nouvelle inscription : un "Mon magasin" vide est créé, puis laisse la place à l'invitation.
    $guest = User::factory()->create(['phone' => '+237699000001']);
    Store::createFor($guest);
    $token = DeviceRegistrar::login($guest, device());

    api($this, $token)->getJson('/api/me')->assertJsonPath('pending_invitations', 1);
    $id = api($this, $token)->getJson('/api/invitations')->assertOk()
        ->assertJsonPath('invitations.0.store.name', 'Mon magasin')->json('invitations.0.id');
    api($this, $token)->postJson("/api/invitations/$id/accept")->assertOk()
        ->assertJsonPath('store.id', $store->id)
        ->assertJsonPath('role', 'SELLER');
    expect(Store::count())->toBe(1);
    api($this, $token)->postJson("/api/invitations/$id/accept")->assertNotFound();
});

it('invitation valable 7 jours, limite de collaborateurs, pas de doublon', function () {
    [, $owner, $store] = account();
    $store->update(['max_members' => 2]);
    api($this, $owner)->postJson('/api/stores/current/invitations', ['phone' => '699000001', 'role' => 'MANAGER'])->assertCreated();
    api($this, $owner)->postJson('/api/stores/current/invitations', ['phone' => '699000002', 'role' => 'SELLER'])
        ->assertStatus(422)->assertJsonPath('code', 'members_limit');
    api($this, $owner)->postJson('/api/stores/current/invitations', ['phone' => '699000001', 'role' => 'OWNER'])->assertStatus(422);

    $guest = User::factory()->create(['phone' => '+237699000001']);
    $token = DeviceRegistrar::login($guest, device());
    $this->travel(8)->days();
    api($this, $token)->getJson('/api/invitations')->assertJsonCount(0, 'invitations');
});

it('OWNER change le rôle et retire un collaborateur, mais pas lui-même', function () {
    [$ownerUser, $owner, $store] = account();
    [$seller, $sellerToken] = member($store, 'SELLER');

    api($this, $owner)->putJson("/api/stores/current/members/{$seller->id}", ['role' => 'MANAGER'])->assertOk();
    expect($seller->roleIn($store))->toBe('MANAGER');
    api($this, $owner)->putJson("/api/stores/current/members/{$ownerUser->id}", ['role' => 'SELLER'])->assertStatus(422);

    api($this, $owner)->deleteJson("/api/stores/current/members/{$seller->id}")->assertOk();
    api($this, $sellerToken)->getJson('/api/stores/current')->assertUnauthorized();
});

it('droits effectifs pour chaque rôle', function (string $role, bool $settings, bool $members) {
    [, , $store] = account();
    [, $token] = member($store, $role);

    api($this, $token)->getJson('/api/stores/current')->assertOk()->assertJsonPath('role', $role);
    $res = api($this, $token)->putJson('/api/stores/current', ['name' => 'Autre nom']);
    $settings ? $res->assertOk() : $res->assertForbidden()->assertJsonPath('code', 'forbidden');
    $res = api($this, $token)->getJson('/api/stores/current/members');
    $members ? $res->assertOk() : $res->assertForbidden();
    $res = api($this, $token)->postJson('/api/stores/current/invitations', ['phone' => '699000009', 'role' => 'SELLER']);
    $members ? $res->assertCreated() : $res->assertForbidden();
})->with([
    'OWNER' => ['OWNER', true, true],
    'MANAGER' => ['MANAGER', false, false],
    'SELLER' => ['SELLER', false, false],
]);

it('les permissions envoyées à l’app suivent le rôle', function () {
    [, , $store] = account();
    [, $seller] = member($store, 'SELLER');
    $perms = api($this, $seller)->getJson('/api/me')->json('permissions');
    expect($perms)->toContain('sales.create')->not->toContain('purchase_price')->not->toContain('margin');
});

it('isolation : un magasin ne voit ni ne touche les données d’un autre', function () {
    [, $tokenA, $storeA] = account();
    [, $tokenB, $storeB] = account();
    [$sellerB] = member($storeB, 'SELLER');

    api($this, $tokenB)->postJson('/api/stores/current/invitations', ['phone' => '699000007', 'role' => 'SELLER'])->assertCreated();
    $invB = StoreInvitation::withoutGlobalScope('store')->first();

    api($this, $tokenA)->getJson('/api/stores/current/members')
        ->assertJsonCount(1, 'members')->assertJsonCount(0, 'invitations');
    api($this, $tokenA)->deleteJson("/api/stores/current/invitations/{$invB->id}")->assertNotFound();
    api($this, $tokenA)->deleteJson("/api/stores/current/members/{$sellerB->id}")->assertNotFound();
    api($this, $tokenA)->putJson('/api/stores/current', ['name' => 'Pirate'])->assertOk();
    expect($storeB->fresh()->name)->toBe('Mon magasin')
        ->and($sellerB->roleIn($storeB))->toBe('SELLER');
});

it('supprimer le compte du propriétaire laisse le magasin au gérant', function () {
    [, $owner, $store] = account();
    [$manager] = member($store, 'MANAGER');
    api($this, $owner)->deleteJson('/api/me', ['pin' => '4826'])->assertOk();
    expect($manager->roleIn($store))->toBe('OWNER');
});
