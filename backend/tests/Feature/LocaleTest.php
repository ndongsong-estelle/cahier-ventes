<?php

use App\Models\Product;
use App\Models\Setting;
use App\Models\Store;
use App\Sms\SmsSender;
use Illuminate\Support\Str;

function en($test)
{
    return $test->withHeaders(['X-App-Locale' => 'en']);
}

/** Les en-têtes restent d'une requête à l'autre dans un test : on repasse explicitement en français. */
function fr($test)
{
    return $test->withHeaders(['X-App-Locale' => 'fr']);
}

it('messages d’erreur de l’API en anglais avec X-App-Locale: en, en français sinon', function () {
    $body = ['phone' => '12', 'pin' => '4826', 'device' => device()];
    $this->postJson('/api/auth/register', $body)->assertJson(['code' => 'invalid_phone', 'message' => 'Ce numéro ne semble pas correct.']);
    en($this)->postJson('/api/auth/register', $body)->assertJson(['code' => 'invalid_phone', 'message' => 'This number does not look right.']);
    $this->withHeaders(['X-App-Locale' => 'de'])->postJson('/api/auth/register', $body)->assertJson(['message' => 'Ce numéro ne semble pas correct.']);
});

it('messages avec valeurs : code faux, verrouillage, montant trop grand', function () {
    Setting::put('whatsapp_enabled', false);
    Setting::put('sms_enabled', false);
    $this->postJson('/api/auth/register', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])->assertCreated();
    $bad = ['phone' => '690123456', 'pin' => '9999', 'device' => device()];
    en($this)->postJson('/api/auth/login', $bad)->assertJson(['code' => 'wrong_pin', 'message' => 'That is not the right PIN.']);
    foreach (range(1, 4) as $i) {
        en($this)->postJson('/api/auth/login', $bad);
    }
    expect(en($this)->postJson('/api/auth/login', $bad)->json('message'))->toMatch('/^Too many attempts\\. Try again in \\d+ minutes\\.$/');
});

it('premier magasin nommé dans la langue de l’app', function () {
    Setting::put('whatsapp_enabled', false);
    Setting::put('sms_enabled', false);
    en($this)->postJson('/api/auth/register', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])->assertCreated();
    fr($this)->postJson('/api/auth/register', ['phone' => '690123457', 'pin' => '4826', 'device' => device()])->assertCreated();
    expect(Store::orderBy('id')->pluck('name')->all())->toBe(['My shop', 'Mon magasin']);
});

it('reçu PDF et exports dans la langue de l’app, montants au format anglais', function () {
    [, $token, $store] = account();
    $product = Product::create(['id' => (string) Str::uuid(), 'store_id' => $store->id, 'name' => 'Rice', 'selling_price' => 15000, 'track_stock' => false]);
    $saleId = (string) Str::uuid();
    api($this, $token)->postJson('/api/sales', [
        'id' => $saleId,
        'items' => [['product_id' => $product->id, 'quantity' => 1]],
        'payment' => ['id' => (string) Str::uuid(), 'amount' => 5000, 'method' => 'cash'],
        'customer' => ['id' => (string) Str::uuid(), 'name' => 'Awa'],
    ])->assertCreated();

    $pdf = en(api($this, $token))->get("/api/invoices/$saleId/pdf")->assertOk()->getContent();
    expect($pdf)->toContain('Receipt')->toContain('Balance due')->toContain('15,000')->not->toContain('Reste');
    $fr = fr(api($this, $token))->get("/api/invoices/$saleId/pdf")->getContent();
    expect($fr)->toContain('Reste')->not->toContain('Balance due');

    $csv = en(api($this, $token))->get('/api/exports/payments.csv')->assertOk();
    expect($csv->getContent())->toContain('Date;Sale;Customer;Amount;Method;Type')->toContain('Cash;Payment');
    expect($csv->headers->get('Content-Disposition'))->toContain('payments-');
    expect(fr(api($this, $token))->get('/api/exports/payments.csv')->getContent())->toContain('Espèces;Paiement');
});

it('SMS envoyé dans la langue de l’app', function () {
    Setting::put('whatsapp_enabled', false);
    Setting::put('sms_enabled', true);
    $sent = [];
    $this->mock(SmsSender::class)->shouldReceive('send')->andReturnUsing(function ($to, $msg) use (&$sent) {
        $sent[] = $msg;
    });
    en($this)->postJson('/api/auth/sms/send', ['phone' => '690123456', 'device' => device()])->assertCreated();
    expect($sent[0])->toStartWith('Sellam Now: your code is ');
});

it('chaque phrase traduite a sa version anglaise, sans accent, et chaque marqueur :x est gardé', function () {
    $en = json_decode(file_get_contents(lang_path('en.json')), true);
    expect(count($en))->toBeGreaterThan(80);
    foreach ($en as $fr => $text) {
        expect($text)->not->toBe('')->not->toMatch('/[éèàùâêîôûç«»]/u');
        preg_match_all('/:[a-z]+/', $fr, $a);
        preg_match_all('/:[a-z]+/', $text, $b);
        expect($b[0])->toEqualCanonicalizing($a[0], $fr);
    }
});
