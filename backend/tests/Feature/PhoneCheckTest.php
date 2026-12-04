<?php

use App\Models\Store;
use App\Models\User;
use App\Services\DeviceRegistrar;
use Illuminate\Support\Str;

/** Compte non vérifié (mode sans vérification) : [user, token, store, productId]. */
function unverifiedShop($test): array
{
    $user = User::factory()->unverified()->create();
    $store = Store::createFor($user);
    $token = DeviceRegistrar::login($user, device());
    $productId = api($test, $token)->postJson('/api/products', [
        'id' => (string) Str::uuid(), 'name' => 'Riz', 'selling_price' => 1000,
    ])->assertCreated()->json('product.id');

    return [$user, $token, $store, $productId];
}

function sellOne($test, string $token, string $productId, array $over = [])
{
    return api($test, $token)->postJson('/api/sales', array_merge([
        'id' => (string) Str::uuid(),
        'items' => [['product_id' => $productId, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 1000, 'method' => 'cash'],
    ], $over));
}

beforeEach(fn () => config(['pilote.verify_remind_after' => 30, 'pilote.verify_block_after' => 50]));

it('numéro non vérifié : rien avant 30 ventes, relance à 30, nouvelles ventes en attente à 50', function () {
    [, $token, , $productId] = unverifiedShop($this);
    api($this, $token)->getJson('/api/me')->assertJsonPath('store.phone_check', [
        'status' => 'ok', 'sales_count' => 0, 'remind_after' => 30, 'block_after' => 50,
    ]);

    foreach (range(1, 29) as $i) {
        sellOne($this, $token, $productId)->assertCreated();
    }
    sellOne($this, $token, $productId)->assertCreated()->assertJsonPath('phone_check.status', 'remind');
    foreach (range(31, 49) as $i) {
        sellOne($this, $token, $productId)->assertCreated();
    }
    sellOne($this, $token, $productId)->assertCreated()->assertJsonPath('phone_check.status', 'blocked');

    sellOne($this, $token, $productId)->assertForbidden()->assertJsonPath('code', 'phone_unverified');
    api($this, $token)->getJson('/api/me')->assertJsonPath('store.phone_check.status', 'blocked');
});

it('vente faite hors ligne avant le blocage : acceptée à l’envoi ; une vente rejouée reste acceptée', function () {
    [, $token, $store, $productId] = unverifiedShop($this);
    $before = now()->subHour()->toIso8601String();
    foreach (range(1, 50) as $i) {
        sellOne($this, $token, $productId);
    }
    expect($store->fresh()->phone_check_blocked_at)->not->toBeNull();

    sellOne($this, $token, $productId, ['sold_at' => $before])->assertCreated();
    $id = (string) Str::uuid();
    sellOne($this, $token, $productId, ['id' => $id, 'sold_at' => $before])->assertCreated();
    sellOne($this, $token, $productId, ['id' => $id, 'sold_at' => $before])->assertOk()->assertJson(['replayed' => true]);
    sellOne($this, $token, $productId, ['sold_at' => now()->addMinute()->toIso8601String()])->assertForbidden();
});

it('numéro vérifié depuis /admin : ventes et invitations reprennent', function () {
    [$user, $token, , $productId] = unverifiedShop($this);
    foreach (range(1, 50) as $i) {
        sellOne($this, $token, $productId);
    }
    sellOne($this, $token, $productId)->assertForbidden();
    api($this, $token)->postJson('/api/stores/current/invitations', ['phone' => '677000111', 'role' => 'SELLER'])
        ->assertForbidden()->assertJsonPath('code', 'phone_unverified');

    $this->withSession(['admin' => true])->post("/admin/comptes/{$user->id}/numero-verifie")->assertRedirect();

    sellOne($this, $token, $productId)->assertCreated()->assertJsonPath('phone_check.status', 'verified');
    api($this, $token)->postJson('/api/stores/current/invitations', ['phone' => '677000111', 'role' => 'SELLER'])->assertCreated();
});

it('message de blocage dans la langue de l’app', function () {
    [, $token, , $productId] = unverifiedShop($this);
    config(['pilote.verify_remind_after' => 1, 'pilote.verify_block_after' => 1]);
    sellOne($this, $token, $productId)->assertCreated();
    api($this, $token)->withHeaders(['X-App-Locale' => 'en'])->postJson('/api/sales', [
        'id' => (string) Str::uuid(), 'items' => [['product_id' => $productId, 'quantity' => 1]],
    ])->assertForbidden()->assertJsonPath('message', "Verify the owner's number on WhatsApp to keep selling.");
});

it('/admin : liste des numéros à vérifier, recherche par derniers chiffres, bouton Vérifier', function () {
    [$user, $token, , $productId] = unverifiedShop($this);
    sellOne($this, $token, $productId);
    $verified = User::factory()->create();
    Store::createFor($verified);
    $last4 = substr($user->phone, -4);

    $this->withSession(['admin' => true])->get('/admin')->assertOk()
        ->assertSee('Numéros à vérifier')->assertSee($user->phone)
        ->assertSee(route('admin.verified', $user->id), false)
        ->assertDontSee(route('admin.verified', $verified->id), false);
    $this->withSession(['admin' => true])->get('/admin?numero='.$last4)->assertSee($user->phone);
    $this->withSession(['admin' => true])->get('/admin?numero=00000000')->assertSee('Aucun compte non vérifié avec ce numéro.');
});
