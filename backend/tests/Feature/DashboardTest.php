<?php

use Illuminate\Support\Str;

function dashProduct($test, string $token, int $price, ?int $qty = null, ?int $threshold = null, string $name = 'Riz'): string
{
    return api($test, $token)->postJson('/api/products', array_filter([
        'id' => (string) Str::uuid(), 'name' => $name, 'selling_price' => $price,
        'stock_quantity' => $qty, 'low_stock_threshold' => $threshold,
    ], fn ($v) => $v !== null))->json('product.id');
}

it('cohérence ventes / encaissé / dettes', function () {
    [, $token] = account();
    $p = dashProduct($this, $token, 10000);
    $cid = (string) Str::uuid();

    // Comptant : ventes et encaissé.
    api($this, $token)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 10000, 'method' => 'cash']]);
    // Crédit : ventes et dettes, pas l'encaissé.
    api($this, $token)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 2]],
        'customer' => ['id' => $cid, 'name' => 'Marie']]);

    api($this, $token)->getJson('/api/dashboard?period=today')->assertOk()->assertJson([
        'sales_net' => 30000, 'sales_count' => 2, 'collected' => 10000, 'debts_remaining' => 20000, 'customers_with_debt' => 1,
    ]);

    // Paiement de dette : l'encaissé monte, les ventes ne bougent pas, les dettes baissent.
    api($this, $token)->postJson("/api/customers/$cid/payments", ['id' => (string) Str::uuid(), 'amount' => 5000, 'method' => 'cash']);
    api($this, $token)->getJson('/api/dashboard')->assertJson(['sales_net' => 30000, 'collected' => 15000, 'debts_remaining' => 15000]);

    // Annulation de la vente comptant : sortie des ventes, remboursement déduit de l'encaissé.
    $cash = api($this, $token)->getJson('/api/sales?status=PAID')->json('sales.0.id');
    api($this, $token)->postJson("/api/sales/$cash/cancel", ['reason' => 'Erreur']);
    $d = api($this, $token)->getJson('/api/dashboard')->assertJson(['sales_net' => 20000, 'sales_count' => 1, 'collected' => 5000, 'debts_remaining' => 15000])->json();

    // Encaissé + dettes = ventes (aucune vente d'un autre jour).
    expect($d['collected'] + $d['debts_remaining'])->toBe($d['sales_net']);
});

it('périodes : hier, semaine, mois, période personnalisée ; tendance', function () {
    [, $token] = account();
    $p = dashProduct($this, $token, 1000);
    $sell = fn (int $qty, string $at) => api($this, $token)->postJson('/api/sales', ['id' => (string) Str::uuid(),
        'items' => [['product_id' => $p, 'quantity' => $qty]], 'sold_at' => $at,
        'payment' => ['id' => (string) Str::uuid(), 'amount' => $qty * 1000, 'method' => 'cash']])->assertCreated();

    $this->travelTo(now('Africa/Douala')->setDate(2026, 12, 3)->setTime(15, 0));
    $sell(2, now()->subDay()->toIso8601String());   // hier
    $sell(3, now()->toIso8601String());             // aujourd'hui

    api($this, $token)->getJson('/api/dashboard?period=today')->assertJson(['sales_net' => 3000, 'trend_percent' => 50]);
    api($this, $token)->getJson('/api/dashboard?period=yesterday')->assertJson(['sales_net' => 2000]);
    api($this, $token)->getJson('/api/dashboard?period=week')->assertJson(['sales_net' => 5000]);
    api($this, $token)->getJson('/api/dashboard?period=month')->assertJson(['sales_net' => 5000]);
    api($this, $token)->getJson('/api/dashboard?period=custom&from=2026-12-02&to=2026-12-02')->assertJson(['sales_net' => 2000]);
    api($this, $token)->getJson('/api/dashboard?period=custom&from=2026-12-05&to=2026-12-02')->assertStatus(422);

    $series = api($this, $token)->getJson('/api/dashboard?period=today')->json('series');
    expect($series)->toHaveCount(24)->and(array_sum($series))->toBe(3000)->and($series[15])->toBe(3000);
});

it('alertes stock, articles, dernières ventes', function () {
    [, $token] = account();
    dashProduct($this, $token, 1000, 0, null, 'Sucre');
    dashProduct($this, $token, 1000, 2, 5, 'Lait');
    dashProduct($this, $token, 1000, 50, 5, 'Huile');
    $p = dashProduct($this, $token, 1000);
    api($this, $token)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 1000, 'method' => 'cash']]);

    $d = api($this, $token)->getJson('/api/dashboard')->json();
    expect($d['products_count'])->toBe(4)
        ->and(array_column($d['low_stock'], 'name'))->toBe(['Sucre', 'Lait'])
        ->and($d['latest_sales'])->toHaveCount(1)
        ->and($d['latest_sales'][0]['number'])->toBe('R-000001');
});

it('vendeur : seulement ses ventes du jour, pas de dettes ni de stock', function () {
    [, $owner, $store] = account();
    [, $seller] = member($store, 'SELLER');
    $p = dashProduct($this, $owner, 1000);
    foreach ([[$owner, 5], [$seller, 2]] as [$tok, $qty]) {
        api($this, $tok)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => $qty]],
            'payment' => ['id' => (string) Str::uuid(), 'amount' => $qty * 1000, 'method' => 'cash']]);
    }

    $d = api($this, $seller)->getJson('/api/dashboard?period=month')->assertOk()->json();
    expect($d['period'])->toBe('today')
        ->and($d['scope'])->toBe('mine')
        ->and($d['sales_net'])->toBe(2000)
        ->and($d['collected'])->toBe(2000)
        ->and($d)->not->toHaveKey('debts_remaining')
        ->and($d)->not->toHaveKey('low_stock');
    api($this, $owner)->getJson('/api/dashboard')->assertJson(['sales_net' => 7000, 'scope' => 'store']);
});

it('isolation : le tableau de bord ne mélange pas les magasins', function () {
    [, $a] = account();
    [, $b] = account();
    $p = dashProduct($this, $b, 1000);
    api($this, $b)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 4]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 4000, 'method' => 'cash']]);
    api($this, $a)->getJson('/api/dashboard')->assertJson(['sales_net' => 0, 'collected' => 0, 'products_count' => 0]);
});
