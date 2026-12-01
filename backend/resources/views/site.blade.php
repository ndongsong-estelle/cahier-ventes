@php
    $support = preg_replace('/\D+/', '', (string) config('pilote.support_whatsapp'));
    $hasSupport = strlen($support) >= 9 && ! str_contains((string) config('pilote.support_whatsapp'), 'X');
    $wa = fn (string $text) => $hasSupport ? 'https://wa.me/'.$support.'?text='.rawurlencode($text) : '#contact';
    $trial = $wa("Bonjour, je veux essayer Sellam Now pendant 30 jours pour mon commerce.");
    $question = $wa("Bonjour, j'ai une question sur Sellam Now.");
    $apk = config('pilote.apk_url');
@endphp
<!doctype html>
<html lang="fr">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Sellam Now — vos ventes, sans tracas</title>
    <meta name="description" content="Sellam Now, l'application des petits commerçants camerounais : ventes, stock, clients et dettes, reçus sur WhatsApp. Par Ladons.">
    <meta property="og:title" content="Sellam Now — vos ventes, sans tracas">
    <meta property="og:description" content="Vendez, suivez votre stock et vos dettes clients depuis votre téléphone. Par Ladons.">
    <meta name="theme-color" content="#0E1A4F">
    <link rel="icon" href="/favicon.svg" type="image/svg+xml">
    <style>
        @font-face { font-family: "Instrument Sans"; src: url("/fonts/InstrumentSans-400.ttf") format("truetype"); font-weight: 400; font-display: swap; }
        @font-face { font-family: "Instrument Sans"; src: url("/fonts/InstrumentSans-500.ttf") format("truetype"); font-weight: 500; font-display: swap; }
        @font-face { font-family: "Instrument Sans"; src: url("/fonts/InstrumentSans-600.ttf") format("truetype"); font-weight: 600; font-display: swap; }
        @font-face { font-family: "Bitter"; src: url("/fonts/Bitter-600.ttf") format("truetype"); font-weight: 600; font-display: swap; }

        :root {
            --navy: #0E1A4F; --violet: #4A22B8; --violet-2: #7B5CF0; --coral: #FF4F45; --coral-d: #E8392F;
            --success: #1B873F; --text: #2E3354; --muted: #646985; --line: #E6E4EF;
            --bg: #FFFFFF; --tint: #F7F5FF; --tint-coral: #FFF5F3;
            --r-card: 12px; --r-ctl: 8px;
        }
        * { box-sizing: border-box; }
        html { scroll-behavior: smooth; }
        body { margin: 0; font-family: "Instrument Sans", system-ui, sans-serif; font-size: 17px; line-height: 1.55; color: var(--text); background: var(--bg); }
        h1, h2, h3, .title { font-family: "Bitter", Georgia, serif; font-weight: 600; color: var(--navy); line-height: 1.2; margin: 0; }
        a { color: var(--violet); }
        .wrap { width: min(1120px, 100% - 40px); margin-inline: auto; }
        .dot { display: inline-block; width: .28em; height: .28em; border-radius: 50%; background: var(--coral); margin-left: .08em; vertical-align: baseline; }

        .btn { display: inline-flex; align-items: center; gap: 10px; min-height: 52px; padding: 0 22px; border-radius: var(--r-ctl);
               font-weight: 600; text-decoration: none; border: 1.5px solid transparent; transition: background .15s, border-color .15s; }
        .btn-primary { background: var(--violet); color: #fff; }
        .btn-primary:hover { background: var(--violet-2); }
        .btn-ghost { background: transparent; color: var(--navy); border-color: var(--line); }
        .btn-ghost:hover { border-color: var(--violet-2); }
        .btn-light { background: #fff; color: var(--navy); }
        .btn svg { width: 20px; height: 20px; flex: none; }

        /* En-tête */
        header.top { position: sticky; top: 0; z-index: 10; background: rgba(255,255,255,.94); backdrop-filter: blur(8px); border-bottom: 1px solid var(--line); }
        .top .wrap { display: flex; align-items: center; justify-content: space-between; gap: 16px; height: 68px; }
        .brand { display: flex; align-items: baseline; gap: 10px; text-decoration: none; }
        .brand .title { font-size: 24px; white-space: nowrap; }
        @media (max-width: 520px) { .brand small { display: none; } .brand .title { font-size: 21px; } }
        .brand small { color: var(--muted); font-size: 14px; }
        nav.links { display: flex; gap: 22px; }
        nav.links a { color: var(--text); text-decoration: none; font-weight: 500; }
        nav.links a:hover { color: var(--violet); }
        @media (max-width: 860px) { nav.links { display: none; } .top .btn { min-height: 44px; padding: 0 14px; } }

        /* Accroche */
        .hero { background: var(--navy); color: #fff; overflow: hidden; }
        .hero .wrap { display: grid; grid-template-columns: 1.1fr .9fr; gap: 40px; align-items: center; padding: 72px 0 80px; }
        .hero h1 { color: #fff; font-size: clamp(38px, 5.4vw, 60px); }
        .hero p.lead { font-size: 20px; color: #D9DBEA; max-width: 34ch; margin: 18px 0 30px; }
        .hero .ctas { display: flex; flex-wrap: wrap; gap: 12px; }
        .hero .note { margin-top: 18px; color: #A9ADC8; font-size: 15px; }
        .hero .btn-ghost { color: #fff; border-color: rgba(255,255,255,.35); }
        @media (max-width: 860px) { .hero .wrap { grid-template-columns: 1fr; padding: 48px 0 56px; } }

        /* Téléphone illustratif (données d'exemple) */
        .phone-wrap { display: flex; justify-content: center; position: relative; }
        .phone-wrap::before { content: ""; position: absolute; width: 360px; height: 360px; border-radius: 50%; background: var(--violet); opacity: .35; filter: blur(60px); }
        .phone { position: relative; width: 290px; border-radius: 34px; background: #fff; padding: 12px; box-shadow: 0 30px 60px rgba(0,0,0,.35); color: var(--text); font-size: 13px; }
        .phone .bar { background: var(--navy); color: #fff; border-radius: 22px 22px 0 0; padding: 14px 16px; font-family: "Bitter", serif; font-weight: 600; display: flex; align-items: center; gap: 8px; }
        .phone .bar i { width: 24px; height: 24px; border-radius: 50%; background: #fff; color: var(--violet); display: grid; place-items: center; font-style: normal; font-size: 13px; }
        .phone .screen { padding: 12px; display: grid; gap: 10px; }
        .p-card { background: var(--violet); color: #fff; border-radius: 12px; padding: 12px 14px; }
        .p-card .big { font-family: "Bitter", serif; font-size: 26px; font-weight: 600; }
        .p-card svg { width: 100%; height: 38px; display: block; margin-top: 4px; }
        .p-tiles { display: grid; grid-template-columns: 1fr 1fr; gap: 8px; }
        .p-tile { border: 1px solid var(--line); border-radius: 12px; padding: 10px; text-align: center; }
        .p-tile b { display: block; font-family: "Bitter", serif; font-size: 17px; color: var(--navy); }
        .p-tile span { color: var(--muted); font-size: 12px; }
        .p-btn { background: var(--violet); color: #fff; border-radius: 8px; text-align: center; padding: 11px; font-weight: 600; }
        .p-row { display: flex; justify-content: space-between; border-top: 1px solid var(--line); padding-top: 8px; }
        .p-row em { font-style: normal; color: var(--coral-d); font-weight: 600; }
        .phone .tabs { display: flex; justify-content: space-around; align-items: center; border-top: 1px solid var(--line); padding: 8px 4px 2px; color: var(--muted); font-size: 11px; }
        .phone .tabs .plus { width: 36px; height: 36px; border-radius: 50%; background: var(--violet); color: #fff; display: grid; place-items: center; font-size: 22px; }
        .phone .tabs .on { color: var(--violet); font-weight: 600; }

        section { padding: 80px 0; }
        section.tint { background: var(--tint); }
        .kicker { color: var(--violet); font-weight: 600; text-transform: uppercase; letter-spacing: .08em; font-size: 14px; margin-bottom: 10px; }
        h2 { font-size: clamp(28px, 3.6vw, 40px); max-width: 22ch; }
        .intro { color: var(--muted); max-width: 60ch; margin: 14px 0 0; font-size: 18px; }

        /* Avant / après */
        .compare { display: grid; grid-template-columns: 1fr 1fr; gap: 20px; margin-top: 40px; }
        .compare > div { border-radius: var(--r-card); padding: 26px; }
        .compare .before { background: var(--tint-coral); }
        .compare .after { background: var(--tint); }
        .compare h3 { font-size: 22px; margin-bottom: 12px; }
        .compare ul { margin: 0; padding-left: 20px; }
        .compare li { margin: 8px 0; }
        @media (max-width: 760px) { .compare { grid-template-columns: 1fr; } }

        /* Fonctions */
        .grid { display: grid; grid-template-columns: repeat(3, 1fr); gap: 20px; margin-top: 40px; }
        .feature { background: #fff; border: 1px solid var(--line); border-radius: var(--r-card); padding: 24px; }
        .feature .ico { width: 46px; height: 46px; border-radius: 12px; background: var(--tint); color: var(--violet); display: grid; place-items: center; margin-bottom: 14px; }
        .feature.debt .ico { background: var(--tint-coral); color: var(--coral-d); }
        .feature .ico svg { width: 24px; height: 24px; }
        .feature h3 { font-size: 20px; margin-bottom: 8px; }
        .feature p { margin: 0; color: var(--text); }
        @media (max-width: 960px) { .grid { grid-template-columns: 1fr 1fr; } }
        @media (max-width: 620px) { .grid { grid-template-columns: 1fr; } }

        /* Étapes */
        .steps { display: grid; grid-template-columns: repeat(3, 1fr); gap: 24px; margin-top: 40px; counter-reset: s; }
        .step { position: relative; padding-top: 56px; }
        .step::before { counter-increment: s; content: counter(s); position: absolute; top: 0; left: 0; width: 42px; height: 42px; border-radius: 50%;
                        background: var(--violet); color: #fff; font-family: "Bitter", serif; font-size: 20px; display: grid; place-items: center; }
        .step h3 { font-size: 20px; margin-bottom: 6px; }
        .step p { margin: 0; color: var(--muted); }
        @media (max-width: 760px) { .steps { grid-template-columns: 1fr; } }

        /* Rôles */
        .roles { display: grid; grid-template-columns: repeat(3, 1fr); gap: 20px; margin-top: 36px; }
        .role { border-radius: var(--r-card); padding: 22px; background: #fff; border: 1px solid var(--line); }
        .role b { font-family: "Bitter", serif; font-size: 19px; color: var(--navy); display: block; margin-bottom: 6px; }
        .role p { margin: 0; color: var(--muted); }
        @media (max-width: 760px) { .roles { grid-template-columns: 1fr; } }

        .chips { display: flex; flex-wrap: wrap; gap: 10px; margin-top: 26px; }
        .chips span { border: 1px solid var(--line); border-radius: 999px; padding: 8px 16px; background: #fff; }

        /* Offre */
        .offer { display: grid; grid-template-columns: 1fr 1fr; gap: 24px; margin-top: 40px; align-items: stretch; }
        .offer .card { border-radius: var(--r-card); padding: 30px; border: 1px solid var(--line); background: #fff; }
        .offer .card.main { background: var(--navy); color: #fff; border: none; }
        .offer .card.main h3 { color: #fff; }
        .offer h3 { font-size: 26px; margin-bottom: 8px; }
        .offer ul { padding-left: 20px; margin: 16px 0 24px; }
        .offer li { margin: 8px 0; }
        @media (max-width: 760px) { .offer { grid-template-columns: 1fr; } }

        /* Questions */
        details { border-bottom: 1px solid var(--line); padding: 18px 0; }
        details summary { cursor: pointer; font-weight: 600; color: var(--navy); font-size: 18px; list-style: none; display: flex; justify-content: space-between; gap: 16px; }
        details summary::after { content: "+"; color: var(--violet); font-size: 24px; line-height: 1; }
        details[open] summary::after { content: "–"; }
        details p { margin: 10px 0 0; color: var(--muted); max-width: 70ch; }
        .faq { margin-top: 30px; max-width: 820px; }

        .final { background: var(--violet); color: #fff; text-align: center; }
        .final h2 { color: #fff; margin-inline: auto; }
        .final p { color: #E4DDFB; font-size: 19px; margin: 14px auto 28px; max-width: 46ch; }
        .final .ctas { display: flex; flex-wrap: wrap; gap: 12px; justify-content: center; }
        .final .btn-ghost { color: #fff; border-color: rgba(255,255,255,.4); }

        footer { background: var(--navy); color: #A9ADC8; padding: 36px 0; font-size: 15px; }
        footer .wrap { display: flex; flex-wrap: wrap; justify-content: space-between; gap: 16px; align-items: center; }
        footer .by { display: flex; align-items: center; gap: 10px; color: #fff; }
        footer .by img { width: 30px; height: 30px; }
        footer a { color: #D9DBEA; }
        .sr { position: absolute; left: -9999px; }
    </style>
</head>
<body>
@php
    $icon = [
        'cart' => '<path d="M3 4h2l2.4 11.2a2 2 0 0 0 2 1.6h7.7a2 2 0 0 0 2-1.5L21 8H6.2"/><circle cx="10" cy="20" r="1.4"/><circle cx="17" cy="20" r="1.4"/>',
        'box' => '<path d="M21 8 12 3 3 8v8l9 5 9-5z"/><path d="m3 8 9 5 9-5M12 13v8"/>',
        'people' => '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M18 14a6.5 6.5 0 0 1 3.5 6"/>',
        'receipt' => '<path d="M6 3h12v18l-3-2-3 2-3-2-3 2z"/><path d="M9 8h6M9 12h6M9 16h3"/>',
        'chart' => '<path d="M4 20V4M4 20h16"/><path d="m7 15 4-4 3 3 5-6"/>',
        'team' => '<circle cx="12" cy="7" r="3.5"/><path d="M5 21a7 7 0 0 1 14 0"/><path d="m16.5 14.5 1.5 1.5 3-3"/>',
        'cloud' => '<path d="M7 18a4.5 4.5 0 0 1-.6-9A6 6 0 0 1 18 8.5a4.5 4.5 0 0 1-.5 9.5z"/><path d="M12 11v5M9.5 13.5 12 11l2.5 2.5"/>',
        'wa' => '<path d="M4 20l1.3-4A8 8 0 1 1 8.4 19z"/><path d="M9 8.5c0 3.6 2.9 6.5 6.5 6.5l1-1.6-2-1-1 .8a4.5 4.5 0 0 1-2.2-2.2l.8-1-1-2z"/>',
        'shield' => '<path d="M12 3 4 6v6c0 4.5 3.4 8.2 8 9 4.6-.8 8-4.5 8-9V6z"/><path d="m8.5 12 2.5 2.5 4.5-5"/>',
    ];
    $svg = fn (string $name) => '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">'.$icon[$name].'</svg>';
@endphp

<header class="top">
    <div class="wrap">
        <a class="brand" href="#">
            <span class="title">Sellam Now<span class="dot"></span></span>
            <small>par Ladons</small>
        </a>
        <nav class="links" aria-label="Sections">
            <a href="#fonctions">Fonctions</a>
            <a href="#comment">Comment ça marche</a>
            <a href="#equipe">Votre équipe</a>
            <a href="#offre">Offre</a>
            <a href="#questions">Questions</a>
        </nav>
        <a class="btn btn-primary" href="{{ $trial }}">{!! $svg('wa') !!} Essayer</a>
    </div>
</header>

<main>
<section class="hero">
    <div class="wrap">
        <div>
            <h1>Vos ventes, sans tracas<span class="dot"></span></h1>
            <p class="lead">L'application des petits commerçants : vendez en quelques touchers, suivez votre stock et vos dettes clients, envoyez le reçu sur WhatsApp.</p>
            <div class="ctas">
                <a class="btn btn-light" href="{{ $trial }}">{!! $svg('wa') !!} Essayer 30 jours gratuitement</a>
                @if ($apk)
                    <a class="btn btn-ghost" href="{{ $apk }}">Télécharger l'app Android</a>
                @else
                    <a class="btn btn-ghost" href="#fonctions">Voir les fonctions</a>
                @endif
            </div>
            <p class="note">Pour Android. Simple, en français, pensé pour le Cameroun.</p>
        </div>
        <div class="phone-wrap" aria-hidden="true">
            <div class="phone">
                <div class="bar"><i>B</i> Boutique exemple</div>
                <div class="screen">
                    <div class="p-card">
                        <div style="display:flex;justify-content:space-between"><span>Aujourd'hui</span><span>↑ +12 %</span></div>
                        <div class="big">125 000 FCFA</div>
                        <svg viewBox="0 0 200 40" preserveAspectRatio="none"><path d="M0 36 L30 30 L60 32 L90 22 L120 24 L150 12 L200 4" fill="none" stroke="#fff" stroke-width="2.5"/></svg>
                    </div>
                    <div class="p-tiles">
                        <div class="p-tile"><b>12</b><span>Ventes</span></div>
                        <div class="p-tile"><b>98 500</b><span>Encaissé</span></div>
                        <div class="p-tile"><b style="color:var(--coral-d)">3</b><span>Clients avec dette</span></div>
                        <div class="p-tile"><b>245</b><span>Articles</span></div>
                    </div>
                    <div class="p-btn">+ Nouvelle vente</div>
                    <div class="p-row"><span>R-000125 · Marie</span><em>Doit 3 000</em></div>
                </div>
                <div class="tabs"><span class="on">Accueil</span><span>Articles</span><span class="plus">+</span><span>Clients</span><span>Plus</span></div>
            </div>
        </div>
    </div>
</section>

<section>
    <div class="wrap">
        <div class="kicker">Fini le cahier qui se perd</div>
        <h2>Tout votre commerce dans votre téléphone</h2>
        <div class="compare">
            <div class="before">
                <h3>Avec le cahier</h3>
                <ul>
                    <li>On ne sait plus qui doit combien, ni depuis quand.</li>
                    <li>Les totaux du soir se font à la main, avec des erreurs.</li>
                    <li>On découvre la rupture quand le client est devant soi.</li>
                    <li>Le cahier mouillé ou perdu, et tout est perdu.</li>
                </ul>
            </div>
            <div class="after">
                <h3>Avec Sellam Now</h3>
                <ul>
                    <li>Chaque dette est notée, avec un rappel WhatsApp prêt à partir.</li>
                    <li>Ventes, encaissé et dettes calculés tout seuls, au franc près.</li>
                    <li>Une alerte quand un article est presque fini.</li>
                    <li>Vos données sont gardées en sécurité : changez de téléphone sans rien perdre.</li>
                </ul>
            </div>
        </div>
    </div>
</section>

<section class="tint" id="fonctions">
    <div class="wrap">
        <div class="kicker">Fonctions</div>
        <h2>L'essentiel, sans complication</h2>
        <p class="intro">Des écrans clairs, de gros boutons, des formulaires courts. Les détails restent repliés tant que vous n'en avez pas besoin.</p>
        <div class="grid">
            <article class="feature">
                <div class="ico">{!! $svg('cart') !!}</div>
                <h3>Vente rapide</h3>
                <p>Cherchez l'article, ajustez la quantité, ajoutez une remise en montant ou en %, encaissez. Un article manque ? Créez-le sans quitter la vente.</p>
            </article>
            <article class="feature">
                <div class="ico">{!! $svg('box') !!}</div>
                <h3>Articles et stock</h3>
                <p>Photo, prix, quantité. Suivez le stock seulement des articles qui comptent ; les autres se vendent librement. Chaque ajustement est noté avec son motif.</p>
            </article>
            <article class="feature debt">
                <div class="ico">{!! $svg('people') !!}</div>
                <h3>Clients et dettes</h3>
                <p>Paiement complet, partiel ou à crédit. Voyez qui doit combien et depuis quand, encaissez par morceaux, relancez sur WhatsApp en un toucher.</p>
            </article>
            <article class="feature">
                <div class="ico">{!! $svg('receipt') !!}</div>
                <h3>Reçus sur WhatsApp</h3>
                <p>Un reçu numéroté en PDF, avec le nom de votre magasin, à envoyer au client par WhatsApp ou par tout autre moyen.</p>
            </article>
            <article class="feature">
                <div class="ico">{!! $svg('chart') !!}</div>
                <h3>Tableau de bord</h3>
                <p>Ventes du jour, de la semaine ou du mois, argent encaissé, dettes restantes, bénéfice estimé et articles à recommander. Export Excel pour votre comptable.</p>
            </article>
            <article class="feature">
                <div class="ico">{!! $svg('cloud') !!}</div>
                <h3>Même sans réseau</h3>
                <p>Le réseau coupe ? La vente est gardée sur le téléphone et part toute seule au retour du réseau, une seule fois, sans doublon.</p>
            </article>
        </div>
    </div>
</section>

<section id="comment">
    <div class="wrap">
        <div class="kicker">Comment ça marche</div>
        <h2>Prêt en quelques minutes</h2>
        <div class="steps">
            <div class="step">
                <h3>Votre numéro</h3>
                <p>Installez l'app et entrez votre numéro +237. Il est vérifié par WhatsApp ou par SMS ; votre magasin est créé tout seul.</p>
            </div>
            <div class="step">
                <h3>Vos articles</h3>
                <p>Ajoutez vos articles avec un prix, une photo si vous voulez, et la quantité seulement si vous suivez le stock.</p>
            </div>
            <div class="step">
                <h3>Vendez</h3>
                <p>Touchez « + », encaissez, partagez le reçu. Le soir, l'Accueil vous dit combien vous avez vendu et encaissé.</p>
            </div>
        </div>
    </div>
</section>

<section class="tint" id="equipe">
    <div class="wrap">
        <div class="kicker">Votre équipe</div>
        <h2>Chacun son rôle, vous gardez la main</h2>
        <p class="intro">Invitez vos vendeurs avec leur numéro. Chacun voit ce dont il a besoin, rien de plus.</p>
        <div class="roles">
            <div class="role"><b>Propriétaire</b><p>Tout : magasin, équipe, chiffres, bénéfice, exports.</p></div>
            <div class="role"><b>Gérant</b><p>Articles, stock, ventes, clients et chiffres du magasin.</p></div>
            <div class="role"><b>Vendeur</b><p>Vend, encaisse les dettes, consulte articles et clients. Ne voit ni les prix d'achat ni la marge.</p></div>
        </div>
        <div class="chips" aria-label="Pour quels commerces">
            <span>Boutiques de quartier</span><span>Alimentation</span><span>Cosmétiques</span><span>Habillement et pagnes</span>
            <span>Quincaillerie</span><span>Téléphonie et accessoires</span><span>Restauration</span><span>Vente en ligne sur WhatsApp</span>
        </div>
    </div>
</section>

<section>
    <div class="wrap" style="display:grid;grid-template-columns:auto 1fr;gap:24px;align-items:start">
        <div class="feature" style="border:none;padding:0;background:none"><div class="ico" style="width:56px;height:56px">{!! $svg('shield') !!}</div></div>
        <div>
            <h2>Vos chiffres restent les vôtres</h2>
            <p class="intro">Chaque magasin ne voit que ses données. Les photos ne sont jamais publiques. Une vente ou un paiement ne s'efface pas : une annulation s'ajoute à l'historique, avec son motif. Rien n'est vendu ni donné à d'autres.
                <a href="{{ route('privacy') }}">Lire la page de confidentialité</a>.</p>
        </div>
    </div>
</section>

<section class="tint" id="offre">
    <div class="wrap">
        <div class="kicker">Offre</div>
        <h2>Commencez gratuitement</h2>
        <div class="offer">
            <div class="card main">
                <h3>Essai gratuit de 30 jours</h3>
                <p>Toutes les fonctions, dès la création de votre compte. Sans carte, sans engagement.</p>
                <ul>
                    <li>Ventes, stock, clients et dettes</li>
                    <li>Reçus PDF et rappels WhatsApp</li>
                    <li>Tableau de bord et exports</li>
                    <li>Jusqu'à 3 personnes dans le magasin</li>
                </ul>
                <a class="btn btn-light" href="{{ $trial }}">{!! $svg('wa') !!} Démarrer l'essai</a>
            </div>
            <div class="card">
                <h3>Ensuite, un abonnement simple</h3>
                <p>À la fin de l'essai, nous convenons ensemble d'un abonnement adapté à votre commerce et au nombre de personnes de votre équipe.</p>
                <ul>
                    <li>Vos données restent consultables à tout moment</li>
                    <li>Les dettes clients restent encaissables</li>
                    <li>Plus de personnes dans l'équipe sur demande</li>
                </ul>
                <a class="btn btn-ghost" href="{{ $question }}">Parler à l'équipe Ladons</a>
            </div>
        </div>
    </div>
</section>

<section id="questions">
    <div class="wrap">
        <div class="kicker">Questions</div>
        <h2>Les questions qu'on nous pose</h2>
        <div class="faq">
            <details>
                <summary>Sur quels téléphones Sellam Now fonctionne-t-il ?</summary>
                <p>Sur les téléphones Android 8 ou plus récents, y compris les modèles d'entrée de gamme. L'app est pensée pour les petits écrans et les grandes polices.</p>
            </details>
            <details>
                <summary>Faut-il internet en permanence ?</summary>
                <p>Non. Il faut du réseau pour se connecter la première fois. Ensuite, une vente faite sans réseau est gardée sur le téléphone et envoyée dès que le réseau revient.</p>
            </details>
            <details>
                <summary>Je change de téléphone : est-ce que je perds tout ?</summary>
                <p>Non. Vos articles, ventes et clients sont gardés sur nos serveurs. Connectez-vous avec le même numéro sur le nouveau téléphone et tout est là.</p>
            </details>
            <details>
                <summary>Mes vendeurs peuvent-ils voir mon bénéfice ?</summary>
                <p>Non. Le prix d'achat et le bénéfice sont réservés au propriétaire. Un vendeur voit seulement ses propres ventes du jour.</p>
            </details>
            <details>
                <summary>Comment mes clients reçoivent-ils leur reçu ?</summary>
                <p>Après l'encaissement, touchez « Partager le reçu » : le PDF part par WhatsApp ou par l'application de votre choix.</p>
            </details>
            <details>
                <summary>Est-ce que Sellam Now encaisse l'argent à ma place ?</summary>
                <p>Non. Vous notez le moyen de paiement (espèces, Orange Money, MTN Mobile Money, virement…) ; l'argent ne passe jamais par Sellam Now.</p>
            </details>
        </div>
    </div>
</section>

<section class="final" id="contact">
    <div class="wrap">
        <h2>Prêt à ranger le cahier ?</h2>
        <p>Écrivez-nous sur WhatsApp : nous vous aidons à installer l'app et à ajouter vos premiers articles.</p>
        <div class="ctas">
            <a class="btn btn-light" href="{{ $trial }}">{!! $svg('wa') !!} Essayer 30 jours gratuitement</a>
            @if ($apk)
                <a class="btn btn-ghost" href="{{ $apk }}">Télécharger l'app Android</a>
            @endif
        </div>
        @unless ($hasSupport)
            <p style="font-size:16px">Contact : <a style="color:#fff" href="https://ladons.app">ladons.app</a></p>
        @endunless
    </div>
</section>
</main>

<footer>
    <div class="wrap">
        <div class="by"><img src="/brand/ladons-symbole.svg" alt=""> <span>Sellam Now, par Ladons</span></div>
        <div><a href="{{ route('privacy') }}">Confidentialité</a> · <a href="https://ladons.app">ladons.app</a> · © {{ date('Y') }} Ladons Digital Solutions</div>
    </div>
</footer>
</body>
</html>
