<?php

use App\Http\Controllers\ClientErrorController;
use App\Models\ClientError;
use App\Models\Setting;
use App\Support\Usage;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;
use Monolog\Formatter\JsonFormatter;

beforeEach(function () {
    // Le journal d'utilisation va dans un fichier temporaire lisible par le test.
    $this->usageLog = storage_path('logs/usage-test-'.Str::random(8).'.log');
    config(['logging.channels.usage' => [
        'driver' => 'single', 'path' => $this->usageLog, 'level' => 'info', 'formatter' => JsonFormatter::class,
    ]]);
    Log::forgetChannel('usage');
});

afterEach(fn () => @unlink($this->usageLog));

/** Lignes du journal d'utilisation : [message, context]. */
function usageLines($test): array
{
    if (! is_file($test->usageLog)) {
        return [];
    }

    return array_map(function ($l) {
        $d = json_decode($l, true);

        return [$d['message'], $d['context'], $d['level_name']];
    }, file($test->usageLog, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES));
}

function clientError(array $overrides = []): array
{
    return array_merge([
        'id' => (string) Str::uuid(),
        'kind' => 'flutter',
        'message' => 'Null check operator used on a null value',
        'stack' => "#0      SaleScreen.build (package:sellam_now/features/sales/ui/sale_screen.dart:88:12)\n#1      StatelessElement.build (package:flutter/src/widgets/framework.dart:5:1)",
        'screen' => '/sales/new',
        'breadcrumbs' => ['écran /home', 'écran /sales/new', 'toucher Encaisser'],
        'occurred_at' => now()->subMinute()->toIso8601String(),
    ], $overrides);
}

it('une ligne par requête API : route, statut, durée, compte, magasin, version — jamais le contenu', function () {
    [$user, $token, $store] = account();
    $res = api($this, $token)->withHeaders(['X-App-Version' => '2.1.0', 'X-Platform' => 'android 13', 'X-App-Locale' => 'en'])
        ->getJson('/api/products')->assertOk();
    expect(Str::isUuid($res->headers->get('X-Request-Id')))->toBeTrue();

    $this->postJson('/api/auth/login', ['phone' => '690123456', 'pin' => '4826', 'device' => device()]);

    $http = collect(usageLines($this))->where(0, 'http')->values();
    expect($http)->toHaveCount(2);
    expect($http[0][1])->toMatchArray([
        'method' => 'GET', 'route' => 'api/products', 'status' => 200, 'user' => $user->id, 'store' => $store->id,
        'app' => '2.1.0', 'platform' => 'android 13', 'lang' => 'en', 'rid' => $res->headers->get('X-Request-Id'),
    ]);
    expect($http[0][1]['ms'])->toBeInt();
    expect($http[1][1]['route'])->toBe('api/auth/login');
    expect(file_get_contents($this->usageLog))->not->toContain('4826')->not->toContain('690123456');
});

it('l’identifiant de requête envoyé par l’app est repris, sinon un nouveau est créé', function () {
    $rid = (string) Str::uuid();
    $this->withHeaders(['X-Request-Id' => $rid])->getJson('/api/auth/config')->assertHeader('X-Request-Id', $rid);
    $other = $this->withHeaders(['X-Request-Id' => 'pas-un-uuid'])->getJson('/api/auth/config')->headers->get('X-Request-Id');
    expect($other)->not->toBe('pas-un-uuid')->and(Str::isUuid($other))->toBeTrue();
});

it('refus et erreurs : niveau notice ou error, avec le code métier', function () {
    [, $token] = account();
    api($this, $token)->getJson('/api/sales/'.Str::uuid())->assertNotFound();
    $line = collect(usageLines($this))->firstWhere(0, 'http');
    expect($line[2])->toBe('NOTICE')->and($line[1]['status'])->toBe(404);
});

it('vérification WhatsApp : événements avec numéro masqué', function () {
    Setting::put('whatsapp_enabled', true);
    Setting::put('sms_enabled', false);
    $this->postJson('/api/auth/whatsapp/init', ['phone' => '690123456', 'device' => device()])->assertCreated();
    $this->postJson('/api/auth/whatsapp/simulate', ['phone' => '699999999', 'text' => 'SELLAM-123456'])->assertOk();

    $events = collect(usageLines($this))->where(0, '!=', 'http')->keyBy(0);
    expect($events['otp.whatsapp.init'][1]['phone'])->toBe('+23769****456');
    expect($events['otp.whatsapp.message'][1])->toMatchArray(['outcome' => 'no_request', 'phone' => '+23769****999']);
    expect(file_get_contents($this->usageLog))->not->toContain('690123456');
});

it('masque des numéros', function () {
    expect(Usage::maskPhone('+237690123456'))->toBe('+23769****456')
        ->and(Usage::maskPhone(null))->toBeNull()
        ->and(Usage::maskPhone('123'))->toBe('***');
});

it('erreurs de l’app : enregistrées, rattachées au compte, un rapport renvoyé n’est gardé qu’une fois', function () {
    [$user, $token, $store] = account();
    $error = clientError();
    $payload = ['errors' => [$error], 'app_version' => '2.1.0', 'platform' => 'android 13', 'locale' => 'fr', 'device_id' => 'abc'];

    api($this, $token)->postJson('/api/client-errors', $payload)->assertStatus(202)->assertJson(['received' => 1, 'new' => 1]);
    api($this, $token)->postJson('/api/client-errors', $payload)->assertStatus(202)->assertJson(['new' => 0]);

    $row = ClientError::sole();
    expect($row)->user_id->toBe($user->id)->store_id->toBe($store->id)->screen->toBe('/sales/new')
        ->app_version->toBe('2.1.0')->locale->toBe('fr');
    expect($row->breadcrumbs)->toBe($error['breadcrumbs']);
    expect(collect(usageLines($this))->where(0, 'client.error'))->toHaveCount(2);
});

it('erreurs de l’app avant connexion, validation et limites de taille', function () {
    $this->postJson('/api/client-errors', ['errors' => [clientError([
        'message' => str_repeat('x', 2000),
        'occurred_at' => now()->addDays(3)->toIso8601String(), // horloge du téléphone en avance
    ])]])->assertStatus(202);
    $row = ClientError::sole();
    expect($row->user_id)->toBeNull()
        ->and(strlen($row->message))->toBeLessThanOrEqual(500)
        ->and($row->occurred_at->isFuture())->toBeFalse();

    $this->postJson('/api/client-errors', ['errors' => [clientError(['kind' => 'autre'])]])->assertUnprocessable();
    $this->postJson('/api/client-errors', ['errors' => array_fill(0, 21, clientError())])->assertUnprocessable();
    $this->postJson('/api/client-errors', ['errors' => []])->assertUnprocessable();
});

it('même bug = même empreinte, malgré les nombres et lignes qui changent', function () {
    $a = ClientErrorController::fingerprint('api', 'Erreur 500 sur la vente 1234', '#0 x (package:sellam_now/a.dart:10:2)');
    $b = ClientErrorController::fingerprint('api', 'Erreur 500 sur la vente 98', '#0 x (package:sellam_now/a.dart:12:5)');
    $c = ClientErrorController::fingerprint('api', 'Autre erreur', '#0 x (package:sellam_now/a.dart:10:2)');
    expect($a)->toBe($b)->not->toBe($c);
});

it('/admin/erreurs : erreurs regroupées, détail avec pile et derniers écrans, réservé à l’admin', function () {
    [, $token] = account();
    $first = clientError();
    api($this, $token)->postJson('/api/client-errors', ['errors' => [$first, clientError(), clientError(['message' => 'Autre bug', 'stack' => null])]]);
    $fingerprint = ClientError::find($first['id'])->fingerprint;

    $this->get('/admin/erreurs')->assertRedirect();
    $this->withSession(['admin' => true])->get('/admin/erreurs')->assertOk()
        ->assertSee('Null check operator used on a null value')->assertSee('Autre bug')
        ->assertSeeInOrder(['Null check operator', '/sales/new', '2']);
    $this->withSession(['admin' => true])->get("/admin/erreurs/$fingerprint")->assertOk()
        ->assertSee('sale_screen.dart:88')->assertSee('toucher Encaisser');
    $this->withSession(['admin' => true])->get('/admin/erreurs/'.str_repeat('a', 40))->assertNotFound();
});

it('journal:resume résume la journée', function () {
    $day = now()->format('Y-m-d');
    $path = storage_path("logs/usage-$day.log");
    $backup = is_file($path) ? file_get_contents($path) : null;
    $line = fn ($m, $c, $level = 'INFO') => json_encode(['message' => $m, 'context' => $c, 'level_name' => $level]);
    file_put_contents($path, implode("\n", [
        $line('http', ['method' => 'GET', 'route' => 'api/products', 'status' => 200, 'ms' => 40, 'user' => 1, 'store' => 1, 'app' => '2.1.0']),
        $line('http', ['method' => 'POST', 'route' => 'api/sales', 'status' => 500, 'ms' => 2500, 'user' => 2, 'store' => 2, 'app' => '2.0.0']),
        $line('otp.whatsapp.message', ['outcome' => 'no_request']),
    ])."\n");

    try {
        $this->artisan('journal:resume')
            ->expectsOutputToContain('Requêtes : 2 · comptes actifs : 2 · magasins actifs : 2')
            ->expectsOutputToContain('Erreurs serveur (5xx) : 1')
            ->expectsOutputToContain('Requêtes lentes')
            ->expectsOutputToContain('WhatsApp : no_request 1')
            ->assertSuccessful();
        $this->artisan('journal:resume', ['--jour' => '2001-01-01'])->expectsOutputToContain('Aucun journal')->assertSuccessful();
    } finally {
        $backup === null ? unlink($path) : file_put_contents($path, $backup);
    }
});
