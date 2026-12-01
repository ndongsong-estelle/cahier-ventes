<?php

use App\Pdf\SimplePdf;
use Illuminate\Support\Str;

/** Le texte tel qu'il est écrit dans le PDF (WinAnsi, parenthèses échappées). */
function inPdf(string $text): string
{
    return '('.str_replace(['\\', '(', ')'], ['\\\\', '\\(', '\\)'], SimplePdf::encode($text)).')';
}

it('le reçu PDF contient magasin, numéro, client, lignes, remise, total, payé, reste', function () {
    [, $token, $store] = account();
    $store->update(['name' => 'Chez Awa', 'city' => 'Yaoundé', 'address' => 'Marché Mokolo']);
    $p = api($this, $token)->postJson('/api/products', ['id' => (string) Str::uuid(), 'name' => 'Riz parfumé', 'selling_price' => 2500])->json('product.id');
    $sale = api($this, $token)->postJson('/api/sales', [
        'id' => (string) Str::uuid(),
        'items' => [['product_id' => $p, 'quantity' => 3]],
        'discount' => ['type' => 'fixed', 'value' => 500],
        'customer' => ['id' => (string) Str::uuid(), 'name' => 'Marie Mboko', 'phone' => '+237690123456'],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 4000, 'method' => 'cash'],
    ])->json('sale');

    $res = api($this, $token)->get("/api/invoices/{$sale['id']}/pdf")->assertOk()->assertHeader('Content-Type', 'application/pdf');
    $pdf = $res->getContent();

    expect($pdf)->toStartWith('%PDF-1.4')->toEndWith("%%EOF\n")
        ->toContain(inPdf('Chez Awa'))
        ->toContain(inPdf('Yaoundé'))
        ->toContain(inPdf('Reçu R-000001'))
        ->toContain(inPdf('Client : Marie Mboko (+237690123456)'))
        ->toContain(inPdf('Riz parfumé'))
        ->toContain(inPdf("2\u{00A0}500\u{00A0}FCFA"))
        ->toContain(inPdf("7\u{00A0}500\u{00A0}FCFA"))
        ->toContain(inPdf("- 500\u{00A0}FCFA"))
        ->toContain(inPdf("7\u{00A0}000\u{00A0}FCFA"))
        ->toContain(inPdf("4\u{00A0}000\u{00A0}FCFA"))
        ->toContain(inPdf("3\u{00A0}000\u{00A0}FCFA"))
        ->toContain(inPdf('Reste à payer'))
        ->toContain(inPdf('Sellam Now, par Ladons'));
});

it('accès contrôlé : autre magasin refusé, vendeur limité à ses ventes', function () {
    [, $owner, $store] = account();
    [, $seller] = member($store, 'SELLER');
    [, $other] = account();
    $p = api($this, $owner)->postJson('/api/products', ['id' => (string) Str::uuid(), 'name' => 'Sac', 'selling_price' => 1000])->json('product.id');
    $id = api($this, $owner)->postJson('/api/sales', [
        'id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 1000, 'method' => 'cash'],
    ])->json('sale.id');

    api($this, $other)->get("/api/invoices/$id/pdf")->assertNotFound();
    api($this, $seller)->get("/api/invoices/$id/pdf")->assertNotFound();
    app('auth')->forgetGuards();
    $this->withHeaders(['Authorization' => ''])->getJson("/api/invoices/$id/pdf")->assertUnauthorized();
});
