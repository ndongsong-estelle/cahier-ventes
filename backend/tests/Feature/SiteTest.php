<?php

it('la page d’accueil présente Sellam Now, par Ladons', function () {
    config(['pilote.support_whatsapp' => '+237690000000', 'pilote.apk_url' => null]);
    $this->get('/')->assertOk()
        ->assertSee('Sellam Now')
        ->assertSee('par Ladons')
        ->assertSee('Vos ventes, sans tracas')
        ->assertSee('Clients et dettes')
        ->assertSee('Essai gratuit de 30 jours')
        ->assertSee('https://wa.me/237690000000?text=', false)
        ->assertSee('href="'.route('privacy').'"', false)
        ->assertDontSee("Télécharger l'app Android");
});

it('le bouton de téléchargement n’apparaît qu’avec un lien d’APK', function () {
    config(['pilote.apk_url' => 'https://sellam.ladons.app/sellam-now.apk']);
    $this->get('/')->assertSee("Télécharger l'app Android")->assertSee('https://sellam.ladons.app/sellam-now.apk', false);
});

it('sans numéro d’aide configuré, les boutons mènent au contact plutôt qu’à un lien cassé', function () {
    config(['pilote.support_whatsapp' => '+237XXXXXXXXX']);
    $this->get('/')->assertOk()->assertDontSee('wa.me', false)->assertSee('href="#contact"', false)->assertSee('ladons.app');
});

it('polices et logo servis par le site, sans CDN', function () {
    foreach (['fonts/InstrumentSans-400.ttf', 'fonts/Bitter-600.ttf', 'brand/ladons-symbole.svg', 'favicon.svg'] as $f) {
        expect(file_exists(public_path($f)))->toBeTrue($f);
    }
    $this->get('/')->assertDontSee('cdn.tailwindcss.com', false);
});

it('version anglaise : /en et /en/privacy, vocabulaire du commerce', function () {
    config(['pilote.support_whatsapp' => '+237690000000']);
    $this->get('/en')->assertOk()
        ->assertSee('<html lang="en">', false)
        ->assertSee('Your sales, hassle-free')
        ->assertSee('Customers and credit')
        ->assertSee('Sales assistant')
        ->assertSee('cost prices')
        ->assertSee('30-day free trial')
        ->assertSee('href="'.route('privacy.en').'"', false)
        ->assertSee(rawurlencode('Hello, I would like to try Sellam Now'), false)
        ->assertDontSee('Vos ventes, sans tracas');
    $this->get('/en/privacy')->assertOk()
        ->assertSee('Sellam Now: your information')
        ->assertSee('Delete my account')
        ->assertSee('at +237690000000')
        ->assertDontSee('cdn.tailwindcss.com', false);
});

it('menu de langue : chaque page renvoie vers la même page dans l’autre langue', function () {
    $this->get('/')->assertSee('<details class="lang">', false)
        ->assertSee('href="'.route('home.en').'" hreflang="en"', false)
        ->assertSee('<link rel="alternate" hreflang="en" href="'.route('home.en').'">', false)
        ->assertSee('>English<', false)->assertSee('>Français<', false);
    $this->get('/en/privacy')->assertSee('href="'.route('privacy').'" hreflang="fr"', false)
        ->assertSee('href="'.route('home.en').'"', false);
    $this->get('/confidentialite')->assertSee('<html lang="fr">', false)->assertSee('href="'.route('privacy.en').'"', false);
    expect(app()->getLocale())->toBe(config('app.locale'));
});

it('les textes français et anglais ont exactement les mêmes clés', function () {
    $shape = function (array $a) use (&$shape) {
        return collect($a)->map(fn ($v) => is_array($v) ? $shape($v) : (is_null($v) ? 'null' : 'str'))->all();
    };
    foreach (['site', 'privacy'] as $file) {
        $fr = require lang_path("fr/$file.php");
        $en = require lang_path("en/$file.php");
        expect($shape($en))->toBe($shape($fr), $file);
    }
});
