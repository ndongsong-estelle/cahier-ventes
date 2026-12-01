<?php

use App\Models\Customer;
use App\Models\Payment;
use Illuminate\Support\Str;

/** Vente à crédit pour un client (créé au besoin), renvoie l'id de la vente. */
function creditSale($test, string $token, string $productId, string $customerId, int $qty, int $paidNow = 0, ?string $soldAt = null): string
{
    return api($test, $token)->postJson('/api/sales', array_filter([
        'id' => (string) Str::uuid(),
        'items' => [['product_id' => $productId, 'quantity' => $qty]],
        'customer' => ['id' => $customerId, 'name' => 'Marie Mboko', 'phone' => '+237690123456'],
        'payment' => $paidNow > 0 ? ['id' => (string) Str::uuid(), 'amount' => $paidNow, 'method' => 'cash'] : null,
        'sold_at' => $soldAt,
    ]))->assertCreated()->json('sale.id');
}

function prod($test, string $token, int $price): string
{
    return api($test, $token)->postJson('/api/products', ['id' => (string) Str::uuid(), 'name' => 'Pagne', 'selling_price' => $price])->json('product.id');
}

it('crée un client (idempotent), le cherche, le modifie', function () {
    [, $token] = account();
    $c = ['id' => (string) Str::uuid(), 'name' => 'Paul Nguimatsia', 'phone' => '677 98 76 54'];
    api($this, $token)->postJson('/api/customers', $c)->assertCreated()->assertJsonPath('customer.phone', '+237677987654');
    api($this, $token)->postJson('/api/customers', $c)->assertOk();
    api($this, $token)->postJson('/api/customers', ['id' => (string) Str::uuid(), 'name' => 'X', 'phone' => '12'])->assertStatus(422);
    expect(Customer::count())->toBe(1);

    api($this, $token)->getJson('/api/customers?search=paul')->assertJsonCount(1, 'customers')->assertJsonPath('customers.0.balance', 0);
    api($this, $token)->putJson("/api/customers/{$c['id']}", ['name' => 'Paul N.'])->assertJsonPath('customer.name', 'Paul N.');
});

it('solde, historique ; paiement réparti du plus ancien au plus récent', function () {
    [, $token] = account();
    $p = prod($this, $token, 5000);
    $cid = (string) Str::uuid();
    $old = creditSale($this, $token, $p, $cid, 1, 1000, now()->subDays(5)->toIso8601String()); // reste 4000
    $new = creditSale($this, $token, $p, $cid, 2, 0, now()->subDay()->toIso8601String());       // reste 10000

    api($this, $token)->getJson("/api/customers/$cid/balance")->assertJson(['balance' => 14000, 'total_bought' => 15000, 'total_paid' => 1000]);

    $res = api($this, $token)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 6000, 'method' => 'mtn_momo'])
        ->assertCreated()->assertJsonPath('balance', 8000);
    expect(array_column($res->json('payments'), 'amount'))->toBe([4000, 2000])
        ->and(array_column($res->json('payments'), 'sale_id'))->toBe([$old, $new]);

    $card = api($this, $token)->getJson("/api/customers/$cid")->assertOk();
    $card->assertJson(['customer' => ['name' => 'Marie Mboko', 'balance' => 8000]]);
    expect($card->json('sales'))->toHaveCount(2)
        ->and($card->json('sales.1.status'))->toBe('PAID')
        ->and($card->json('sales.0.status'))->toBe('PARTIALLY_PAID')
        ->and($card->json('payments'))->toHaveCount(3);
});

it('paiement partiel puis final ; refusé au-delà du solde ; idempotent', function () {
    [, $token] = account();
    $p = prod($this, $token, 10000);
    $cid = (string) Str::uuid();
    creditSale($this, $token, $p, $cid, 1);

    api($this, $token)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 12000, 'method' => 'cash'])
        ->assertStatus(422)->assertJson(['code' => 'amount_too_big', 'max' => 10000]);
    $pay = ['id' => (string) Str::uuid(), 'amount' => 4000, 'method' => 'cash'];
    api($this, $token)->postJson("/api/customers/$cid/payments", $pay)->assertCreated()->assertJsonPath('balance', 6000);
    api($this, $token)->postJson("/api/customers/$cid/payments", $pay)->assertOk()->assertJsonPath('replayed', true);
    api($this, $token)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 6000, 'method' => 'orange_money'])
        ->assertJsonPath('balance', 0);
    api($this, $token)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 1, 'method' => 'cash'])
        ->assertStatus(422)->assertJsonPath('message', 'Ce client ne doit rien.');
    expect(Payment::count())->toBe(2);
});

it('remboursement : nouvelle ligne négative, jamais plus que le payé', function () {
    [, $token] = account();
    $p = prod($this, $token, 10000);
    $sale = api($this, $token)->postJson('/api/sales', [
        'id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 10000, 'method' => 'cash'],
        'customer' => ['id' => (string) Str::uuid(), 'name' => 'Awa'],
    ])->json('sale.id');

    api($this, $token)->postJson("/api/sales/$sale/refunds", ['id' => (string) Str::uuid(), 'amount' => 11000, 'method' => 'cash', 'reason' => 'Erreur'])
        ->assertStatus(422)->assertJsonPath('max', 10000);
    api($this, $token)->postJson("/api/sales/$sale/refunds", ['id' => (string) Str::uuid(), 'amount' => 3000, 'method' => 'cash'])
        ->assertStatus(422);
    api($this, $token)->postJson("/api/sales/$sale/refunds", ['id' => (string) Str::uuid(), 'amount' => 3000, 'method' => 'cash', 'reason' => 'Article rendu'])
        ->assertCreated()->assertJson(['sale' => ['paid' => 7000, 'remaining' => 3000, 'status' => 'PARTIALLY_PAID'], 'payment' => ['amount' => -3000, 'kind' => 'refund', 'reason' => 'Article rendu']]);
    expect(Payment::count())->toBe(2);
});

it('dettes : toutes, en cours, régularisées, total dû', function () {
    [, $token] = account();
    $p = prod($this, $token, 5000);
    $marie = (string) Str::uuid();
    $jeanne = (string) Str::uuid();
    creditSale($this, $token, $p, $marie, 1);
    api($this, $token)->postJson('/api/sales', [
        'id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'customer' => ['id' => $jeanne, 'name' => 'Jeanne Djou'],
    ]);
    api($this, $token)->postJson("/api/customers/$jeanne/payments", ['id' => (string) Str::uuid(), 'amount' => 5000, 'method' => 'cash']);
    // Client comptant : jamais en dette.
    api($this, $token)->postJson('/api/sales', [
        'id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 5000, 'method' => 'cash'],
        'customer' => ['id' => (string) Str::uuid(), 'name' => 'Samuel'],
    ]);

    api($this, $token)->getJson('/api/debts?filter=open')->assertJson(['total_due' => 5000])->assertJsonCount(1, 'customers')
        ->assertJsonPath('customers.0.id', $marie);
    api($this, $token)->getJson('/api/debts?filter=settled')->assertJsonCount(1, 'customers')->assertJsonPath('customers.0.id', $jeanne);
    api($this, $token)->getJson('/api/debts?filter=all')->assertJsonCount(2, 'customers');
});

it('une vente annulée ne compte plus dans le solde', function () {
    [, $token] = account();
    $p = prod($this, $token, 5000);
    $cid = (string) Str::uuid();
    $sale = creditSale($this, $token, $p, $cid, 1);
    api($this, $token)->postJson("/api/sales/$sale/cancel", ['reason' => 'Erreur'])->assertOk();
    api($this, $token)->getJson("/api/customers/$cid/balance")->assertJsonPath('balance', 0);
});

it('isolation et droits', function () {
    [, $tokenA] = account();
    [, $tokenB, $storeB] = account();
    [, $sellerB] = member($storeB, 'SELLER');
    $p = prod($this, $tokenB, 5000);
    $cid = (string) Str::uuid();
    creditSale($this, $tokenB, $p, $cid, 1);

    api($this, $tokenA)->getJson("/api/customers/$cid")->assertNotFound();
    api($this, $tokenA)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 100, 'method' => 'cash'])->assertNotFound();
    api($this, $tokenA)->getJson('/api/debts')->assertJson(['total_due' => 0])->assertJsonCount(0, 'customers');

    // Le vendeur encaisse une dette mais ne modifie pas la fiche.
    api($this, $sellerB)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 1000, 'method' => 'cash'])->assertCreated();
    api($this, $sellerB)->putJson("/api/customers/$cid", ['name' => 'X'])->assertForbidden();
});
