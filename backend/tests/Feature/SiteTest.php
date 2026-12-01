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
        ->assertDontSee("Télécharger l'app Android", false);
});

it('le bouton de téléchargement n’apparaît qu’avec un lien d’APK', function () {
    config(['pilote.apk_url' => 'https://sellam.ladons.app/sellam-now.apk']);
    $this->get('/')->assertSee("Télécharger l'app Android", false)->assertSee('https://sellam.ladons.app/sellam-now.apk', false);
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
