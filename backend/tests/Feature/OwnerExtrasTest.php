<?php

use App\Models\Setting;
use App\Models\Store;
use App\Models\User;
use App\Support\VerificationConfig;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

function extrasProduct($test, string $token, int $price, ?int $purchase = null, string $name = 'Pagne'): string
{
    return api($test, $token)->postJson('/api/products', array_filter([
        'id' => (string) Str::uuid(), 'name' => $name, 'selling_price' => $price, 'purchase_price' => $purchase,
    ], fn ($v) => $v !== null))->json('product.id');
}

function extrasSale($test, string $token, array $items, int $paid, array $over = []): string
{
    return api($test, $token)->postJson('/api/sales', array_merge([
        'id' => (string) Str::uuid(), 'items' => $items,
        'payment' => ['id' => (string) Str::uuid(), 'amount' => $paid, 'method' => 'cash'],
    ], $over))->assertCreated()->json('sale.id');
}

it('marge : bénéfice brut et part couverte, prix d’achat figé au moment de la vente', function () {
    [, $owner] = account();
    $withCost = extrasProduct($this, $owner, 10000, 6000);
    $noCost = extrasProduct($this, $owner, 2500, null, 'Savon');
    extrasSale($this, $owner, [['product_id' => $withCost, 'quantity' => 2], ['product_id' => $noCost, 'quantity' => 2]], 25000);

    // Le prix d'achat change ensuite : la marge de la vente passée ne bouge pas.
    api($this, $owner)->putJson("/api/products/$withCost", ['purchase_price' => 9000]);
    api($this, $owner)->getJson('/api/dashboard')->assertJson(['gross_profit' => 8000, 'margin_coverage_percent' => 80]);
});

it('marge : la remise est répartie sur les lignes', function () {
    [, $owner] = account();
    $p = extrasProduct($this, $owner, 10000, 6000);
    extrasSale($this, $owner, [['product_id' => $p, 'quantity' => 1]], 9000, ['discount' => ['type' => 'fixed', 'value' => 1000]]);
    api($this, $owner)->getJson('/api/dashboard')->assertJson(['gross_profit' => 3000, 'margin_coverage_percent' => 100]);
});

it('marge et export : jamais pour le vendeur ni le gérant', function () {
    [, $owner, $store] = account();
    [, $manager] = member($store, 'MANAGER');
    [, $seller] = member($store, 'SELLER');
    $p = extrasProduct($this, $owner, 10000, 6000);
    extrasSale($this, $seller, [['product_id' => $p, 'quantity' => 1]], 10000);

    api($this, $manager)->getJson('/api/dashboard')->assertOk()->assertJsonMissingPath('gross_profit');
    api($this, $seller)->getJson('/api/dashboard')->assertOk()->assertJsonMissingPath('gross_profit');
    api($this, $seller)->getJson('/api/products')->assertJsonMissingPath('products.0.purchase_price');
    api($this, $manager)->get('/api/exports/sales.csv')->assertForbidden();
    api($this, $seller)->get('/api/exports/summary.pdf')->assertForbidden();
});

it('export CSV lisible par Excel : BOM UTF-8, « ; », accents, une ligne par vente', function () {
    [, $owner] = account();
    $p = extrasProduct($this, $owner, 2500, null, 'Riz parfumé');
    extrasSale($this, $owner, [['product_id' => $p, 'quantity' => 2]], 2000, ['customer' => ['id' => (string) Str::uuid(), 'name' => 'Hélène; "La Reine"']]);

    $csv = api($this, $owner)->get('/api/exports/sales.csv')->assertOk()
        ->assertHeader('Content-Type', 'text/csv; charset=UTF-8')->getContent();
    expect($csv)->toStartWith("\xEF\xBB\xBF")
        ->toContain("Numéro;Date;Client;Vendeur;Brut;Remise;Net;Payé;Reste;Statut\r\n")
        ->toContain(';"Hélène; ""La Reine""";')
        ->toContain(';5000;0;5000;2000;3000;Payée en partie');
    expect(substr_count($csv, "\r\n"))->toBe(2);

    $payments = api($this, $owner)->get('/api/exports/payments.csv')->getContent();
    expect($payments)->toContain('R-000001')->toContain(';2000;Espèces;Paiement');
    $debts = api($this, $owner)->get('/api/exports/debts.csv')->getContent();
    expect($debts)->toContain(';3000;');
    api($this, $owner)->get('/api/exports/summary.pdf')->assertOk()->assertHeader('Content-Type', 'application/pdf');
    api($this, $owner)->get('/api/exports/inconnu.csv')->assertNotFound();
});

it('abonnement : essai 30 jours, expiré avec 7 jours de grâce, puis ventes bloquées (dettes toujours encaissables)', function () {
    [, $owner, $store] = account();
    $p = extrasProduct($this, $owner, 1000);
    $cid = (string) Str::uuid();
    api($this, $owner)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 3]], 'customer' => ['id' => $cid, 'name' => 'Paul']]);
    api($this, $owner)->getJson('/api/stores/current')->assertJsonPath('store.subscription.status', 'trial');

    $this->travel(31)->days();
    api($this, $owner)->getJson('/api/stores/current')->assertJson(['store' => ['subscription' => ['status' => 'expired', 'sales_blocked' => false]]]);
    extrasSale($this, $owner, [['product_id' => $p, 'quantity' => 1]], 1000);

    $this->travel(8)->days();
    api($this, $owner)->getJson('/api/me')->assertJsonPath('store.subscription.sales_blocked', true);
    api($this, $owner)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 1000, 'method' => 'cash']])
        ->assertForbidden()->assertJsonPath('code', 'subscription_expired');
    api($this, $owner)->getJson('/api/products')->assertOk();
    api($this, $owner)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 3000, 'method' => 'cash'])->assertCreated();

    // Renouvelé depuis /admin : les ventes reprennent.
    $store->update(['plan' => 'actif', 'plan_expires_at' => now()->addMonth()]);
    extrasSale($this, $owner, [['product_id' => $p, 'quantity' => 1]], 1000);
});

it('admin : canaux de vérification, confirmation pour tout couper', function () {
    config(['pilote.admin_email' => 'estha@example.com', 'pilote.admin_password_hash' => Hash::make('secret-admin')]);
    $this->withSession(['admin' => true])->get('/admin/reglages')->assertOk()->assertSee('Vérification du numéro');

    $this->withSession(['admin' => true])->post('/admin/reglages', ['whatsapp_enabled' => '1', 'sms_enabled' => '0'])->assertRedirect();
    expect(VerificationConfig::mode())->toBe('whatsapp');

    $this->withSession(['admin' => true])->post('/admin/reglages', ['whatsapp_enabled' => '0', 'sms_enabled' => '0'])
        ->assertSessionHasErrors('confirm_unverified');
    expect(VerificationConfig::mode())->toBe('whatsapp');

    $this->withSession(['admin' => true])->post('/admin/reglages', ['whatsapp_enabled' => '0', 'sms_enabled' => '0', 'confirm_unverified' => '1']);
    expect(VerificationConfig::mode())->toBe('none')->and(Setting::get('sms_enabled'))->toBe('0');
});

it('admin : abonnement du magasin, limite de personnes, numéro vérifié', function () {
    $user = User::factory()->create(['phone_verified_at' => null]);
    $store = Store::createFor($user);
    $this->withSession(['admin' => true])->get("/admin/comptes/{$user->id}")->assertOk()->assertSee('Numéro non vérifié');

    $this->withSession(['admin' => true])->post("/admin/magasins/{$store->id}", ['plan' => 'actif', 'plan_expires_at' => '2027-12-31', 'max_members' => 5])->assertRedirect();
    expect($store->fresh()->plan)->toBe('actif')->and($store->fresh()->max_members)->toBe(5);

    $this->withSession(['admin' => true])->post("/admin/comptes/{$user->id}/numero-verifie")->assertRedirect();
    expect($user->fresh()->phone_verified_at)->not->toBeNull();
});
