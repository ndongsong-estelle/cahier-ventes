<?php

namespace App\Http\Controllers;

use Illuminate\Contracts\View\View;
use Illuminate\Support\Facades\App;

/** Site de présentation en français (/, /confidentialite) et en anglais (/en, /en/privacy). */
class SiteController extends Controller
{
    public const LOCALES = ['fr', 'en'];

    /** Même page dans chaque langue, pour le menu de langue et les liens hreflang. */
    private const PAGES = [
        'home' => ['fr' => 'home', 'en' => 'home.en'],
        'privacy' => ['fr' => 'privacy', 'en' => 'privacy.en'],
    ];

    public function home(string $locale = 'fr'): View
    {
        return $this->page('site', 'home', $locale);
    }

    public function privacy(string $locale = 'fr'): View
    {
        return $this->page('confidentialite', 'privacy', $locale);
    }

    private function page(string $view, string $page, string $locale): View
    {
        App::setLocale($locale);
        $alternates = collect(self::PAGES[$page])->map(fn (string $name) => route($name))->all();

        return view($view, [
            'alternates' => $alternates,
            'homeUrl' => route(self::PAGES['home'][$locale]),
            'privacyUrl' => route(self::PAGES['privacy'][$locale]),
        ]);
    }
}
