<?php

use App\Http\Controllers\Admin\AdminController;
use App\Models\Store;
use App\Models\User;
use App\Services\DashboardStats;
use App\Support\WeakPin;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Str;

beforeEach(function () {
    config(['pilote.admin_email' => 'estha@example.com', 'pilote.admin_password_hash' => Hash::make('un-long-secret')]);
});

function admin($test)
{
    return $test->withSession(['admin' => true]);
}

/** Vente factice (montant secret) pour vérifier que l'admin n'affiche que des nombres. */
function adminSale($test, string $token, int $price = 987654): void
{
    $p = api($test, $token)->postJson('/api/products', ['id' => (string) Str::uuid(), 'name' => 'Pagne secret', 'selling_price' => $price])->json('product.id');
    api($test, $token)->postJson('/api/sales', ['id' => (string) Str::uuid(), 'items' => [['product_id' => $p, 'quantity' => 1]],
        'customer' => ['id' => (string) Str::uuid(), 'name' => 'Cliente secrète']])->assertCreated();
}

it('protège /admin et accepte seulement le bon mot de passe', function () {
    $this->get('/admin')->assertRedirect('/admin/login');
    $this->post('/admin/login', ['email' => 'estha@example.com', 'password' => 'faux'])->assertSessionHasErrors('email');
    $this->post('/admin/login', ['email' => 'estha@example.com', 'password' => 'un-long-secret'])->assertRedirect('/admin');
    $this->get('/admin')->assertOk()->assertSee('magasins');
});

it('limite les essais de connexion à 5 par minute', function () {
    foreach (range(1, 5) as $i) {
        $this->post('/admin/login', ['email' => 'estha@example.com', 'password' => 'faux']);
    }
    $this->post('/admin/login', ['email' => 'estha@example.com', 'password' => 'un-long-secret'])->assertStatus(429);
});

it('chiffres des magasins (nombres seulement, jours en heure de Douala)', function () {
    [, $tokenA, $storeA] = account();
    [, $tokenB] = account();
    $storeA->update(['name' => 'Chez Awa']);
    adminSale($this, $tokenA);
    adminSale($this, $tokenA);

    $stats = new DashboardStats(CarbonImmutable::now('Africa/Douala'));
    expect($stats->summary())->toMatchArray(['stores' => 2, 'accounts' => 2, 'active_today' => 1, 'active_7d' => 1]);
    $row = collect($stats->rows())->firstWhere('store', 'Chez Awa');
    expect($row)->toMatchArray(['sales_7d' => 2, 'sales_total' => 2, 'products' => 2, 'customers' => 2, 'members' => 1, 'plan' => 'trial', 'inactive' => false]);
    expect(collect($stats->rows())->firstWhere('store', 'Mon magasin')['inactive'])->toBeTrue();
});

it('le tableau d’admin ne montre ni montants, ni clients, ni articles des magasins', function () {
    [$user, $token] = account();
    adminSale($this, $token);
    admin($this)->get('/admin')->assertOk()->assertDontSee('987')->assertDontSee('Cliente secrète')->assertDontSee('Pagne secret');
    admin($this)->get("/admin/comptes/{$user->id}")->assertOk()->assertDontSee('987')->assertDontSee('Cliente secrète');
});

it('code provisoire : 4 chiffres affichés une fois, à changer, compte débloqué', function () {
    $user = User::factory()->create(['locked_until' => now()->addMinutes(10)]);
    Store::createFor($user);
    $user->forceFill(['failed_pin_attempts' => 3])->save();

    $res = admin($this)->post("/admin/comptes/{$user->id}/code-provisoire")->assertRedirect();
    $pin = $res->getSession()->get('temporary_pin');
    expect($pin)->toMatch('/^\d{4}$/')->and(WeakPin::isWeak($pin))->toBeFalse();

    $user->refresh();
    expect($user->pin_is_temporary)->toBeTrue()->and($user->locked_until)->toBeNull()->and($user->failed_pin_attempts)->toBe(0);

    $this->postJson('/api/auth/login', ['phone' => $user->phone, 'pin' => $pin, 'device' => device()])
        ->assertOk()->assertJson(['must_change_pin' => true]);
    foreach (range(1, 50) as $i) {
        expect(WeakPin::isWeak(AdminController::newPin()))->toBeFalse();
    }
});

it('suppression depuis l admin : compte, téléphones et jetons effacés, numéro à retaper', function () {
    [$user] = account();
    admin($this)->delete("/admin/comptes/{$user->id}", ['confirm_phone' => '+237600000000'])->assertSessionHasErrors('confirm_phone');
    expect(User::find($user->id))->not->toBeNull();

    admin($this)->delete("/admin/comptes/{$user->id}", ['confirm_phone' => $user->phone])->assertRedirect('/admin');
    foreach (['users' => 'id', 'devices' => 'user_id', 'personal_access_tokens' => 'tokenable_id', 'store_user' => 'user_id'] as $table => $col) {
        expect(DB::table($table)->where($col, $user->id)->count())->toBe(0, $table);
    }
    expect(Store::count())->toBe(0);
});

it('notes libres enregistrées', function () {
    $user = User::factory()->create();
    admin($this)->post("/admin/comptes/{$user->id}/notes", ['notes' => 'J+3 : contente'])->assertRedirect();
    expect($user->fresh()->notes)->toBe('J+3 : contente');
});

it('pilote:resume affiche le tableau des magasins', function () {
    [, , $store] = account();
    $store->update(['name' => 'Chez Awa']);
    $this->artisan('pilote:resume')->expectsOutputToContain('Magasins : 1')->assertSuccessful();
});

it('page publique /confidentialite à jour des nouvelles données', function () {
    $this->get('/confidentialite')->assertOk()
        ->assertSee('Sellam Now')
        ->assertSee('articles')
        ->assertSee('clients')
        ->assertSee('photos')
        ->assertSee('Supprimer mon compte')
        ->assertDontSee('copie de votre cahier');
});

it('les tables de la v4 ont disparu', function () {
    foreach (['backups', 'events', 'answers', 'app_errors', 'questions', 'otp_codes'] as $table) {
        expect(Schema::hasTable($table))->toBeFalse($table);
    }
    expect(Schema::hasColumn('users', 'shop_name'))->toBeFalse();
});
