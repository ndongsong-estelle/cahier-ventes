<?php

use App\Models\OtpVerification;
use App\Models\Setting;
use App\Models\Store;
use App\Models\User;
use App\Services\WhatsAppReplier;
use App\Services\WhatsAppWebhook;
use App\Sms\SmsSender;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Schema;

beforeEach(function () {
    config(['otp.whatsapp.app_secret' => 'secret-meta', 'otp.whatsapp.verify_token' => 'verif-token']);
});

function channels(bool $whatsapp, bool $sms): void
{
    Setting::put('whatsapp_enabled', $whatsapp);
    Setting::put('sms_enabled', $sms);
}

/** Envoie un webhook signé comme Meta. */
function metaWebhook($test, array $payload, ?string $secret = 'secret-meta')
{
    $body = json_encode($payload);

    return $test->call('POST', '/api/webhook/whatsapp', [], [], [], [
        'CONTENT_TYPE' => 'application/json',
        'HTTP_X_HUB_SIGNATURE_256' => 'sha256='.hash_hmac('sha256', $body, $secret),
    ], $body);
}

/** Lance une vérification WhatsApp et renvoie [id, code]. */
function whatsappInit($test, string $phone = '690123456'): array
{
    $res = $test->postJson('/api/auth/whatsapp/init', ['phone' => $phone, 'device' => device()])->assertCreated();
    preg_match('/SELLAM-(\d{6})/', urldecode($res->json('wa_link')), $m);

    return [$res->json('id'), $m[1]];
}

it('annonce la bonne configuration dans les 4 cas', function (bool $wa, bool $sms, string $mode) {
    channels($wa, $sms);
    $this->getJson('/api/auth/config')->assertOk()
        ->assertJson(['mode' => $mode, 'whatsapp' => $wa, 'sms' => $sms, 'ttl_seconds' => 600]);

    $init = $this->postJson('/api/auth/whatsapp/init', ['phone' => '690123456', 'device' => device()]);
    $wa ? $init->assertCreated() : $init->assertForbidden()->assertJsonPath('code', 'channel_disabled');

    $this->mock(SmsSender::class)->shouldReceive('send')->times($sms ? 1 : 0);
    $send = $this->postJson('/api/auth/sms/send', ['phone' => '690123456', 'device' => device()]);
    $sms ? $send->assertCreated() : $send->assertForbidden();

    $register = $this->postJson('/api/auth/register', ['phone' => '691111111', 'pin' => '4826', 'device' => device()]);
    $mode === 'none' ? $register->assertCreated() : $register->assertForbidden();
})->with([
    'aucun' => [false, false, 'none'],
    'WhatsApp' => [true, false, 'whatsapp'],
    'SMS' => [false, true, 'sms'],
    'les deux' => [true, true, 'both'],
]);

it('les valeurs du .env servent quand /admin n’a rien changé', function () {
    config(['otp.whatsapp_enabled' => true, 'otp.sms_enabled' => false]);
    $this->getJson('/api/auth/config')->assertJson(['mode' => 'whatsapp']);
});

it('WhatsApp : webhook signé, compte + "Mon magasin" + OWNER, session remise une seule fois', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    $this->getJson("/api/auth/whatsapp/status/$id")->assertOk()->assertJsonPath('status', 'pending')->assertJsonMissingPath('token');

    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"))->assertOk();

    $res = $this->getJson("/api/auth/whatsapp/status/$id")->assertOk()
        ->assertJson(['status' => 'verified', 'created' => true, 'role' => 'OWNER', 'store' => ['name' => 'Mon magasin']])
        ->assertJsonStructure(['token']);
    expect(User::first()->phone_verified_at)->not->toBeNull();
    $this->withToken($res->json('token'))->getJson('/api/me')->assertOk()->assertJsonPath('user.phone', '+237690123456');

    // Non réutilisable : plus de token au second appel.
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJsonPath('status', 'used')->assertJsonMissingPath('token');
});

it('WhatsApp : un numéro existant retrouve son compte et son magasin', function () {
    channels(true, false);
    $user = User::factory()->create(['phone' => '+237690123456', 'pin_hash' => null]);
    Store::createFor($user);

    [$id, $code] = whatsappInit($this);
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"));

    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['created' => false, 'user' => ['id' => $user->id]]);
    expect(User::count())->toBe(1)->and(Store::count())->toBe(1);
});

it('WhatsApp : refuse un mauvais expéditeur, un mauvais code et une signature invalide', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);

    metaWebhook($this, WhatsAppWebhook::fakePayload('+237699999999', "SELLAM-$code"));
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', 'SELLAM-000000'.($code === '000000' ? '1' : '')));
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"), 'autre-secret')->assertStatus(401);

    $this->getJson("/api/auth/whatsapp/status/$id")->assertJsonPath('status', 'pending')->assertJsonMissingPath('token');
});

it('WhatsApp : un webhook rejoué n’est compté qu’une fois', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    $wrong = WhatsAppWebhook::fakePayload('+237690123456', 'SELLAM-'.($code === '111111' ? '222222' : '111111'), 'wamid.rejoue');

    metaWebhook($this, $wrong)->assertOk();
    metaWebhook($this, $wrong)->assertOk();
    expect(OtpVerification::find($id)->attempts)->toBe(1);

    $good = WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code", 'wamid.bon');
    metaWebhook($this, $good);
    metaWebhook($this, $good);
    expect(OtpVerification::find($id)->attempts)->toBe(2)
        ->and(OtpVerification::find($id)->status)->toBe('verified');
});

it('WhatsApp : expire après 10 minutes', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    $this->travel(11)->minutes();

    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"));
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJsonPath('status', 'expired')->assertJsonMissingPath('token');
    expect(User::count())->toBe(0);
});

it('WhatsApp : le code est stocké haché', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    $row = OtpVerification::find($id);
    expect($row->code_hash)->not->toContain($code)
        ->and($row->toArray())->not->toHaveKey('code_hash');
});

it('webhook : répond au challenge de Meta seulement avec le bon jeton', function () {
    $this->get('/api/webhook/whatsapp?hub.mode=subscribe&hub.verify_token=verif-token&hub.challenge=42')
        ->assertOk()->assertSee('42');
    $this->get('/api/webhook/whatsapp?hub.mode=subscribe&hub.verify_token=faux&hub.challenge=42')
        ->assertForbidden();
});

it('pilote log : simulation du webhook, refusée en production', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    $this->postJson('/api/auth/whatsapp/simulate', ['phone' => '690123456', 'text' => "SELLAM-$code"])->assertOk();
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'verified']);

    $this->app['env'] = 'production';
    $this->postJson('/api/auth/whatsapp/simulate', ['phone' => '690123456', 'text' => 'SELLAM-123456'])->assertNotFound();
});

it('SMS : code envoyé, jamais renvoyé par l’API, vérifié une seule fois', function () {
    channels(false, true);
    $sent = null;
    $this->mock(SmsSender::class)->shouldReceive('send')->once()->andReturnUsing(function ($to, $msg) use (&$sent) {
        expect($to)->toBe('+237690123456');
        preg_match('/(\d{6})/', $msg, $m);
        $sent = $m[1];
    });

    $res = $this->postJson('/api/auth/sms/send', ['phone' => '690123456', 'device' => device()])->assertCreated();
    expect(json_encode($res->json()))->not->toContain($sent);
    $id = $res->json('id');

    $wrong = $sent === '000000' ? '000001' : '000000';
    $this->postJson('/api/auth/sms/verify', ['id' => $id, 'code' => $wrong])->assertStatus(422)->assertJsonPath('code', 'wrong_code');
    $this->postJson('/api/auth/sms/verify', ['id' => $id, 'code' => $sent])->assertOk()
        ->assertJson(['status' => 'verified', 'role' => 'OWNER'])->assertJsonStructure(['token']);
    $this->postJson('/api/auth/sms/verify', ['id' => $id, 'code' => $sent])->assertStatus(410);
});

it('SMS : expire après 10 minutes et après 5 essais', function () {
    channels(false, true);
    $this->mock(SmsSender::class)->shouldReceive('send');
    $id = $this->postJson('/api/auth/sms/send', ['phone' => '690123456', 'device' => device()])->json('id');
    foreach (range(1, 5) as $i) {
        $this->postJson('/api/auth/sms/verify', ['id' => $id, 'code' => '999999']);
    }
    $this->postJson('/api/auth/sms/verify', ['id' => $id, 'code' => '999999'])->assertStatus(410);

    $this->travel(2)->minutes();
    $id2 = $this->postJson('/api/auth/sms/send', ['phone' => '690123456', 'device' => device()])->json('id');
    $this->travel(11)->minutes();
    $this->postJson('/api/auth/sms/verify', ['id' => $id2, 'code' => '123456'])->assertStatus(410);
});

it('mode sans vérification : connexion impossible sans le bon code, blocage après 5 erreurs', function () {
    channels(false, false);
    $this->postJson('/api/auth/register', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])->assertCreated();
    $bad = ['phone' => '690123456', 'pin' => '9999', 'device' => device()];
    foreach (range(1, 4) as $i) {
        $this->postJson('/api/auth/login', $bad)->assertStatus(422);
    }
    $this->postJson('/api/auth/login', $bad)->assertStatus(423);
    $this->postJson('/api/auth/login', ['pin' => '4826'] + $bad)->assertStatus(423);
    expect(User::first()->phone_verified_at)->toBeNull();
});

it('passage d’un mode à l’autre : un compte à code secret se connecte par WhatsApp, numéro vérifié', function () {
    channels(false, false);
    $first = $this->postJson('/api/auth/register', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])->json('user.id');

    channels(true, false);
    [$id, $code] = whatsappInit($this);
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"));
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['user' => ['id' => $first, 'phone_verified' => true]]);
    expect(Store::count())->toBe(1);
});

it('couper un canal : la demande en cours reste valable jusqu’à son expiration', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    channels(false, false);
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"));
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'verified']);
    $this->postJson('/api/auth/whatsapp/init', ['phone' => '690123456', 'device' => device()])->assertForbidden();
});

it('table settings absente : /auth/config répond avec les valeurs du .env', function () {
    Schema::drop('settings');
    Cache::flush();
    config(['otp.whatsapp_enabled' => false, 'otp.sms_enabled' => true]);
    $this->getJson('/api/auth/config')->assertOk()->assertJson(['mode' => 'sms']);
});

it('autre erreur de la base : jamais de bascule sur le .env, donc jamais de compte sans vérification', function () {
    channels(false, true); // l'admin a activé le SMS…
    config(['otp.whatsapp_enabled' => false, 'otp.sms_enabled' => false]); // …le .env a tout coupé
    Cache::flush();
    // Panne qui n'est pas « table absente » : la colonne lue n'existe plus.
    Schema::table('settings', fn ($t) => $t->renameColumn('key', 'cle'));

    $this->postJson('/api/auth/register', ['phone' => '690123456', 'pin' => '4826', 'device' => device()])
        ->assertServerError();
    expect(User::count())->toBe(0);
});

/** Pilote Meta avec réponse automatique configurée ; renvoie les messages envoyés par l'API Cloud. */
function metaReplies(): void
{
    config([
        'otp.otp_driver' => 'meta',
        'otp.whatsapp.access_token' => 'jeton-meta',
        'otp.whatsapp.phone_number_id' => '1234567890',
    ]);
    Http::fake(['graph.facebook.com/*' => Http::response(['messages' => [['id' => 'wamid.reponse']]])]);
}

it('WhatsApp : réponse « numéro vérifié » envoyée une seule fois, en réponse au message', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    metaReplies();
    $payload = WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code", 'wamid.utilisateur');
    metaWebhook($this, $payload)->assertOk();
    metaWebhook($this, $payload)->assertOk(); // rejoué par Meta

    Http::assertSentCount(1);
    Http::assertSent(fn ($r) => $r->url() === 'https://graph.facebook.com/v23.0/1234567890/messages'
        && $r->hasHeader('Authorization', 'Bearer jeton-meta')
        && $r['to'] === '237690123456'
        && $r['context']['message_id'] === 'wamid.utilisateur'
        && $r['text']['body'] === WhatsAppReplier::text(WhatsAppReplier::VERIFIED));
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'verified']);
});

it('WhatsApp : mauvais code ou autre numéro → réponse qui explique quoi faire', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    metaReplies();
    $wrong = $code === '000000' ? '000001' : '000000';
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$wrong"));
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237699999999', "SELLAM-$code"));

    $bodies = Http::recorded()->map(fn ($pair) => $pair[0]['text']['body'])->all();
    expect($bodies)->toBe([
        WhatsAppReplier::text(WhatsAppReplier::WRONG_CODE),
        WhatsAppReplier::text(WhatsAppReplier::NO_REQUEST, null), // numéro jamais vu : langue inconnue, les deux langues
    ]);
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'pending']);
});

it('WhatsApp : message sans code ignoré, panne de Meta sans effet sur la vérification', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    metaReplies();
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', 'Bonjour'))->assertOk();
    Http::assertNothingSent();

    Http::fake(['graph.facebook.com/*' => Http::response(['error' => ['message' => 'down']], 500)]);
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"))->assertOk();
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'verified']);
});

it('WhatsApp : sans jeton d’accès, la vérification marche sans réponse', function () {
    channels(true, false);
    [$id, $code] = whatsappInit($this);
    config(['otp.otp_driver' => 'meta', 'otp.whatsapp.access_token' => null]);
    Http::fake();
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$code"))->assertOk();
    Http::assertNothingSent();
    $this->getJson("/api/auth/whatsapp/status/$id")->assertJson(['status' => 'verified']);
});

it('WhatsApp : réponse dans la langue de l’app au moment de la demande', function () {
    channels(true, false);
    $res = $this->withHeaders(['X-App-Locale' => 'en'])
        ->postJson('/api/auth/whatsapp/init', ['phone' => '690123456', 'device' => device()])->assertCreated();
    preg_match('/SELLAM-(\d{6})/', urldecode($res->json('wa_link')), $m);
    metaReplies();
    $wrong = $m[1] === '000000' ? '000001' : '000000';
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-$wrong"));
    metaWebhook($this, WhatsAppWebhook::fakePayload('+237690123456', "SELLAM-{$m[1]}"));

    $bodies = Http::recorded()->map(fn ($pair) => $pair[0]['text']['body'])->all();
    expect($bodies[0])->toStartWith('This code does not match.');
    expect($bodies[1])->toStartWith('Done, your number is verified.');
    expect(WhatsAppReplier::text(WhatsAppReplier::NO_REQUEST, null))
        ->toContain('Nous n\'avons pas de demande')->toContain('We have no pending request');
});
