<?php

use App\Models\Payment;
use App\Models\Product;
use App\Models\Sale;
use App\Models\StockMovement;
use App\Services\SaleService;
use Illuminate\Support\Str;

function uuid(): string
{
    return (string) Str::uuid();
}

/** Crée un article par l'API et renvoie son id. */
function product($test, string $token, int $price, ?int $quantity = null, string $name = 'Article'): string
{
    return api($test, $token)->postJson('/api/products', [
        'id' => uuid(), 'name' => $name, 'selling_price' => $price, 'stock_quantity' => $quantity,
    ])->assertCreated()->json('product.id');
}

function sale(array $items, array $over = []): array
{
    return array_merge(['id' => uuid(), 'items' => $items], $over);
}

function paid(int $amount, string $method = 'cash'): array
{
    return ['payment' => ['id' => uuid(), 'amount' => $amount, 'method' => $method]];
}

it('vente multi-articles : prix copiés, totaux et statut calculés par le serveur', function () {
    [, $token] = account();
    $riz = product($this, $token, 2500, 50, 'Riz');
    $huile = product($this, $token, 3000, null, 'Huile');

    $res = api($this, $token)->postJson('/api/sales', sale([
        ['product_id' => $riz, 'quantity' => 2],
        ['product_id' => $huile, 'quantity' => 1],
    ], paid(8000)))->assertCreated();

    $res->assertJson(['sale' => [
        'number' => 'R-000001', 'gross' => 8000, 'discount' => 0, 'net' => 8000, 'paid' => 8000,
        'remaining' => 0, 'status' => 'PAID',
        'items' => [
            ['name' => 'Riz', 'unit_price' => 2500, 'quantity' => 2, 'total' => 5000],
            ['name' => 'Huile', 'unit_price' => 3000, 'quantity' => 1, 'total' => 3000],
        ],
    ]]);

    // Le prix de l'article change ensuite : la vente garde le prix copié.
    api($this, $token)->putJson("/api/products/$riz", ['selling_price' => 9999]);
    api($this, $token)->getJson('/api/sales/'.$res->json('sale.id'))->assertJsonPath('sale.items.0.unit_price', 2500);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $huile, 'quantity' => 1]], paid(3000)))
        ->assertJsonPath('sale.number', 'R-000002');
});

it('remise fixe et en % (arrondie à l’entier inférieur, jamais plus que le brut)', function () {
    [, $token] = account();
    $p = product($this, $token, 3333);

    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 3]], ['discount' => ['type' => 'fixed', 'value' => 999]] + paid(9000)))
        ->assertJson(['sale' => ['gross' => 9999, 'discount' => 999, 'net' => 9000, 'status' => 'PAID']]);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], ['discount' => ['type' => 'percent', 'value' => 10]] + paid(3000)))
        ->assertJson(['sale' => ['gross' => 3333, 'discount' => 333, 'net' => 3000, 'discount_type' => 'percent']]);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], ['discount' => ['type' => 'fixed', 'value' => 5000]]))
        ->assertStatus(422)->assertJsonPath('code', 'discount_too_big');
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], ['discount' => ['type' => 'percent', 'value' => 120]]))
        ->assertStatus(422);
    expect(SaleService::discount(1000, 'percent', 33))->toBe(330);
});

it('paiement complet, partiel, crédit : client obligatoire s’il reste à payer', function () {
    [, $token] = account();
    $p = product($this, $token, 10000);

    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(4000)))
        ->assertStatus(422)->assertJsonPath('code', 'customer_required');
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]]))
        ->assertStatus(422)->assertJsonPath('code', 'customer_required');

    $customer = ['customer' => ['id' => uuid(), 'name' => 'Marie Mboko', 'phone' => '+237690123456']];
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(4000) + $customer))
        ->assertCreated()->assertJson(['sale' => ['status' => 'PARTIALLY_PAID', 'paid' => 4000, 'remaining' => 6000, 'customer' => ['name' => 'Marie Mboko']]]);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], ['customer_id' => $customer['customer']['id']]))
        ->assertCreated()->assertJson(['sale' => ['status' => 'UNPAID', 'paid' => 0, 'remaining' => 10000]]);
    // Vente comptant sans client.
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(12000)))
        ->assertCreated()->assertJson(['sale' => ['status' => 'PAID', 'paid' => 10000, 'customer' => null], 'change' => 2000]);
});

it('stock : décrément unique et blocage au-delà du disponible', function () {
    [, $token] = account();
    $p = product($this, $token, 1000, 5);

    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 6]], paid(6000)))
        ->assertStatus(422)->assertJson(['code' => 'stock_insufficient', 'items' => [['available' => 5, 'wanted' => 6]]]);
    // Deux lignes du même article comptent ensemble.
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 3], ['product_id' => $p, 'quantity' => 3]], paid(6000)))
        ->assertStatus(422);
    expect(Product::find($p)->stock_quantity)->toBe(5)->and(Sale::count())->toBe(0);

    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 5]], paid(5000)))->assertCreated();
    expect(Product::find($p)->stock_quantity)->toBe(0)
        ->and(StockMovement::where('type', 'sale')->sum('quantity'))->toBe(-5);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(1000)))
        ->assertStatus(422)->assertJsonPath('code', 'stock_insufficient');

    // Rupture d'un article à 0 ; un article non suivi se vend sans limite.
    $free = product($this, $token, 500);
    api($this, $token)->postJson('/api/sales', sale([['product_id' => $free, 'quantity' => 999]], paid(499500)))->assertCreated();
});

it('double soumission : une seule vente, un seul décrément, un seul paiement', function () {
    [, $token] = account();
    $p = product($this, $token, 2000, 10);
    $payload = sale([['product_id' => $p, 'quantity' => 2]], paid(4000));

    api($this, $token)->postJson('/api/sales', $payload)->assertCreated();
    api($this, $token)->postJson('/api/sales', $payload)->assertOk()->assertJsonPath('replayed', true);
    expect(Sale::count())->toBe(1)
        ->and(Payment::count())->toBe(1)
        ->and(Product::find($p)->stock_quantity)->toBe(8);

    [, $other] = account();
    api($this, $other)->postJson('/api/sales', $payload)->assertStatus(409);
});

it('paiement d’une vente : partiel puis final, jamais plus que le reste, idempotent', function () {
    [, $token] = account();
    $p = product($this, $token, 10000);
    $id = api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], ['customer' => ['id' => uuid(), 'name' => 'Paul']]))
        ->json('sale.id');

    $pay = ['id' => uuid(), 'amount' => 3000, 'method' => 'orange_money'];
    api($this, $token)->postJson("/api/sales/$id/payments", $pay)->assertCreated()->assertJsonPath('sale.status', 'PARTIALLY_PAID');
    api($this, $token)->postJson("/api/sales/$id/payments", $pay)->assertOk()->assertJsonPath('replayed', true);
    api($this, $token)->postJson("/api/sales/$id/payments", ['id' => uuid(), 'amount' => 8000, 'method' => 'cash'])
        ->assertStatus(422)->assertJson(['code' => 'amount_too_big', 'max' => 7000]);
    api($this, $token)->postJson("/api/sales/$id/payments", ['id' => uuid(), 'amount' => 7000, 'method' => 'mtn_momo'])
        ->assertJson(['sale' => ['status' => 'PAID', 'remaining' => 0, 'paid' => 10000]]);
    expect(Payment::count())->toBe(2);
});

it('annulation : motif, stock restauré, remboursement, historique gardé', function () {
    [, $token] = account();
    $p = product($this, $token, 2000, 10);
    $id = api($this, $token)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 3]], paid(6000, 'orange_money')))->json('sale.id');
    expect(Product::find($p)->stock_quantity)->toBe(7);

    api($this, $token)->postJson("/api/sales/$id/cancel", [])->assertStatus(422);
    api($this, $token)->postJson("/api/sales/$id/cancel", ['reason' => 'Erreur de saisie'])->assertOk()
        ->assertJson(['sale' => ['status' => 'CANCELLED', 'remaining' => 0, 'paid' => 0, 'cancelled' => ['reason' => 'Erreur de saisie']]]);

    expect(Product::find($p)->stock_quantity)->toBe(10)
        ->and(Payment::where('kind', 'refund')->sole()->amount)->toBe(-6000)
        ->and(Payment::where('kind', 'refund')->sole()->method)->toBe('orange_money')
        ->and(Payment::count())->toBe(2)
        ->and(StockMovement::where('sale_id', $id)->pluck('type')->all())->toBe(['sale', 'cancel'])
        ->and(Sale::count())->toBe(1);

    api($this, $token)->postJson("/api/sales/$id/cancel", ['reason' => 'Encore'])->assertStatus(409);
    api($this, $token)->postJson("/api/sales/$id/payments", ['id' => uuid(), 'amount' => 100, 'method' => 'cash'])->assertStatus(409);
    expect(fn () => Sale::first()->delete())->toThrow(LogicException::class);
});

it('droits : le vendeur vend mais n’annule pas, et ne voit que ses ventes', function () {
    [, $owner, $store] = account();
    [, $seller] = member($store, 'SELLER');
    [, $manager] = member($store, 'MANAGER');
    $p = product($this, $owner, 1000);

    $ownerSale = api($this, $owner)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(1000)))->json('sale.id');
    $sellerSale = api($this, $seller)->postJson('/api/sales', sale([['product_id' => $p, 'quantity' => 1]], paid(1000)))->assertCreated()->json('sale.id');

    api($this, $seller)->getJson('/api/sales')->assertJsonCount(1, 'sales')->assertJsonPath('sales.0.id', $sellerSale);
    api($this, $seller)->getJson("/api/sales/$ownerSale")->assertNotFound();
    api($this, $seller)->postJson("/api/sales/$sellerSale/cancel", ['reason' => 'x y'])->assertForbidden();
    api($this, $manager)->getJson('/api/sales')->assertJsonCount(2, 'sales');
    api($this, $manager)->postJson("/api/sales/$sellerSale/cancel", ['reason' => 'Retour client'])->assertOk();
});

it('isolation : ni articles ni ventes d’un autre magasin', function () {
    [, $tokenA] = account();
    [, $tokenB] = account();
    $pB = product($this, $tokenB, 1000, 5);
    $saleB = api($this, $tokenB)->postJson('/api/sales', sale([['product_id' => $pB, 'quantity' => 1]], paid(1000)))->json('sale.id');

    api($this, $tokenA)->postJson('/api/sales', sale([['product_id' => $pB, 'quantity' => 1]], paid(1000)))
        ->assertStatus(422)->assertJsonPath('code', 'unknown_product');
    api($this, $tokenA)->getJson("/api/sales/$saleB")->assertNotFound();
    api($this, $tokenA)->postJson("/api/sales/$saleB/cancel", ['reason' => 'pirate'])->assertNotFound();
    api($this, $tokenA)->getJson('/api/sales')->assertJsonCount(0, 'sales');
    expect(Product::find($pB)->stock_quantity)->toBe(4);
});
