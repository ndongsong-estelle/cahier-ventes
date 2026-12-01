<?php

use App\Models\Product;
use App\Models\StockMovement;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

function newProduct(array $over = []): array
{
    return array_merge(['id' => (string) Str::uuid(), 'name' => 'Robe wax', 'selling_price' => 15000], $over);
}

it('les 3 états : vide = non suivi, 12 = suivi, 0 = rupture', function () {
    [, $token] = account();

    $untracked = api($this, $token)->postJson('/api/products', newProduct())->assertCreated();
    $untracked->assertJson(['product' => ['track_stock' => false, 'stock_quantity' => null, 'stock_state' => 'untracked']]);

    api($this, $token)->postJson('/api/products', newProduct(['name' => 'Pagne', 'stock_quantity' => 12]))
        ->assertCreated()->assertJson(['product' => ['track_stock' => true, 'stock_quantity' => 12, 'stock_state' => 'ok']]);

    api($this, $token)->postJson('/api/products', newProduct(['name' => 'Sac', 'stock_quantity' => 0]))
        ->assertCreated()->assertJson(['product' => ['track_stock' => true, 'stock_quantity' => 0, 'stock_state' => 'out']]);

    // Un champ vide ne devient jamais 0, même envoyé explicitement à null.
    api($this, $token)->postJson('/api/products', newProduct(['name' => 'Savon', 'stock_quantity' => null]))
        ->assertJsonPath('product.stock_quantity', null);
    expect(StockMovement::where('type', 'initial')->count())->toBe(2);
});

it('refuse un prix ≤ 0 et une quantité négative ou décimale', function () {
    [, $token] = account();
    api($this, $token)->postJson('/api/products', newProduct(['selling_price' => 0]))->assertStatus(422);
    api($this, $token)->postJson('/api/products', newProduct(['selling_price' => -500]))->assertStatus(422);
    api($this, $token)->postJson('/api/products', newProduct(['stock_quantity' => -1]))->assertStatus(422);
    api($this, $token)->postJson('/api/products', newProduct(['stock_quantity' => 1.5]))->assertStatus(422);
    api($this, $token)->postJson('/api/products', newProduct(['selling_price' => 99.5]))->assertStatus(422);
    expect(Product::withoutGlobalScopes()->count())->toBe(0);
});

it('création idempotente : le même UUID renvoie le même article', function () {
    [, $token] = account();
    $p = newProduct(['stock_quantity' => 5]);
    api($this, $token)->postJson('/api/products', $p)->assertCreated();
    api($this, $token)->postJson('/api/products', $p)->assertOk();
    expect(Product::count())->toBe(1)->and(StockMovement::count())->toBe(1);

    [, $other] = account();
    api($this, $other)->postJson('/api/products', $p)->assertStatus(409);
});

it('ajustement avec motif, entrée, sortie, journal (qui, quand, motif)', function () {
    [$user, $token] = account();
    $id = api($this, $token)->postJson('/api/products', newProduct(['stock_quantity' => 10]))->json('product.id');

    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'adjust', 'quantity' => 7])
        ->assertStatus(422)->assertJsonValidationErrors('reason');
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'adjust', 'quantity' => 7, 'reason' => 'Inventaire'])
        ->assertCreated()->assertJson(['movement' => ['quantity' => -3, 'quantity_after' => 7, 'reason' => 'Inventaire'], 'product' => ['stock_quantity' => 7]]);
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'in', 'quantity' => 5])
        ->assertJsonPath('product.stock_quantity', 12);
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'out', 'quantity' => 20, 'reason' => 'Abîmé'])
        ->assertStatus(422);
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'out', 'quantity' => 2, 'reason' => 'Abîmé'])
        ->assertJsonPath('product.stock_quantity', 10);

    $journal = api($this, $token)->getJson("/api/stock/movements?product_id=$id")->assertOk()->json('movements');
    expect(array_column($journal, 'type'))->toBe(['out', 'in', 'adjust', 'initial'])
        ->and($journal[2]['user']['id'])->toBe($user->id)
        ->and($journal[2]['created_at'])->not->toBeNull();
});

it('changement de mode explicite et historisé ; "Définir le stock à zéro"', function () {
    [, $token] = account();
    $id = api($this, $token)->postJson('/api/products', newProduct())->json('product.id');

    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'in', 'quantity' => 3])->assertStatus(422);
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'track', 'quantity' => 0, 'reason' => 'Indisponible'])
        ->assertCreated()->assertJson(['product' => ['track_stock' => true, 'stock_quantity' => 0, 'stock_state' => 'out']]);
    api($this, $token)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'untrack'])
        ->assertJson(['product' => ['track_stock' => false, 'stock_quantity' => null]]);

    expect(StockMovement::where('product_id', $id)->pluck('type')->all())->toBe(['track', 'untrack']);
});

it('le journal ne se modifie ni ne se supprime', function () {
    [, $token] = account();
    api($this, $token)->postJson('/api/products', newProduct(['stock_quantity' => 2]));
    $m = StockMovement::first();
    expect(fn () => $m->update(['quantity' => 99]))->toThrow(LogicException::class);
    expect(fn () => $m->delete())->toThrow(LogicException::class);
});

it('alertes : rupture et seuil', function () {
    [, $token] = account();
    api($this, $token)->postJson('/api/products', newProduct(['name' => 'A', 'stock_quantity' => 0]));
    api($this, $token)->postJson('/api/products', newProduct(['name' => 'B', 'stock_quantity' => 2, 'low_stock_threshold' => 3]))
        ->assertJsonPath('product.stock_state', 'low');
    api($this, $token)->postJson('/api/products', newProduct(['name' => 'C', 'stock_quantity' => 9, 'low_stock_threshold' => 3]));
    api($this, $token)->postJson('/api/products', newProduct(['name' => 'D', 'low_stock_threshold' => 3]))
        ->assertJsonPath('product.low_stock_threshold', null);

    $names = array_column(api($this, $token)->getJson('/api/products?alerts=1')->json('products'), 'name');
    expect($names)->toBe(['A', 'B']);
});

it('modifier un article garde le stock ; recherche ; catégorie créée à la volée ; archivage', function () {
    [, $token] = account();
    $id = api($this, $token)->postJson('/api/products', newProduct(['stock_quantity' => 4, 'category_name' => 'Tissus']))
        ->assertJsonPath('product.category.name', 'Tissus')->json('product.id');
    api($this, $token)->putJson("/api/products/$id", ['name' => 'Robe wax bleue', 'selling_price' => 17000, 'stock_quantity' => 50])
        ->assertOk()->assertJson(['product' => ['name' => 'Robe wax bleue', 'selling_price' => 17000, 'stock_quantity' => 4]]);
    api($this, $token)->putJson("/api/products/$id", ['selling_price' => 0])->assertStatus(422);

    expect(api($this, $token)->getJson('/api/products?search=bleue')->json('products'))->toHaveCount(1);
    api($this, $token)->deleteJson("/api/products/$id")->assertOk();
    expect(api($this, $token)->getJson('/api/products')->json('products'))->toHaveCount(0)
        ->and(Product::withoutGlobalScopes()->count())->toBe(1);
});

it('prix d’achat : OWNER et MANAGER seulement', function () {
    [, $owner, $store] = account();
    [, $seller] = member($store, 'SELLER');
    [, $manager] = member($store, 'MANAGER');
    $id = api($this, $owner)->postJson('/api/products', newProduct(['purchase_price' => 9000]))
        ->assertJsonPath('product.purchase_price', 9000)->json('product.id');

    api($this, $manager)->getJson("/api/products/$id")->assertJsonPath('product.purchase_price', 9000);
    api($this, $seller)->getJson("/api/products/$id")->assertOk()->assertJsonMissingPath('product.purchase_price');

    // Le vendeur crée un article depuis une vente : son prix d'achat est ignoré.
    $sid = api($this, $seller)->postJson('/api/products', newProduct(['name' => 'Sac', 'purchase_price' => 1]))->assertCreated()->json('product.id');
    expect(Product::find($sid)->purchase_price)->toBeNull();
});

it('droits : le vendeur ne modifie ni prix ni stock', function () {
    [, $owner, $store] = account();
    [, $seller] = member($store, 'SELLER');
    $id = api($this, $owner)->postJson('/api/products', newProduct(['stock_quantity' => 3]))->json('product.id');

    api($this, $seller)->putJson("/api/products/$id", ['selling_price' => 1])->assertForbidden();
    api($this, $seller)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'in', 'quantity' => 1])->assertForbidden();
    api($this, $seller)->getJson('/api/products')->assertOk()->assertJsonCount(1, 'products');
});

it('isolation : les articles d’un autre magasin sont invisibles', function () {
    [, $tokenA] = account();
    [, $tokenB] = account();
    $id = api($this, $tokenB)->postJson('/api/products', newProduct(['stock_quantity' => 3]))->json('product.id');

    api($this, $tokenA)->getJson('/api/products')->assertJsonCount(0, 'products');
    api($this, $tokenA)->getJson("/api/products/$id")->assertNotFound();
    api($this, $tokenA)->putJson("/api/products/$id", ['name' => 'X'])->assertNotFound();
    api($this, $tokenA)->postJson('/api/stock/movements', ['product_id' => $id, 'type' => 'in', 'quantity' => 1])->assertNotFound();
    api($this, $tokenA)->getJson("/api/stock/movements?product_id=$id")->assertJsonCount(0, 'movements');
});

it('photo : type et taille contrôlés, stockage privé, URL signée', function () {
    Storage::fake('media');
    [, $token] = account();
    $id = api($this, $token)->postJson('/api/products', newProduct())->json('product.id');

    api($this, $token)->postJson("/api/products/$id/photo", ['photo' => UploadedFile::fake()->create('a.exe', 5, 'application/x-msdownload')])
        ->assertStatus(422);
    $url = api($this, $token)->postJson("/api/products/$id/photo", ['photo' => UploadedFile::fake()->image('robe.jpg')])
        ->assertOk()->json('product.photo_url');
    $path = Product::find($id)->photo_path;
    expect($path)->not->toContain('robe');
    $this->get($url)->assertOk();
    $this->get('/api/media/'.$path)->assertForbidden();
});
