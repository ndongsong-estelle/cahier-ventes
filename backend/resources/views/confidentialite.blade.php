{{-- À faire relire : conformité à la loi camerounaise sur la protection des données personnelles. --}}
@php($support = config('pilote.support_whatsapp'))
<!doctype html>
<html lang="{{ app()->getLocale() }}">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{ __('privacy.title') }}</title>
    <link rel="icon" href="/favicon.svg" type="image/svg+xml">
    <link rel="canonical" href="{{ $alternates[app()->getLocale()] }}">
    @foreach ($alternates as $code => $url)
        <link rel="alternate" hreflang="{{ $code }}" href="{{ $url }}">
    @endforeach
    <style>
        @font-face { font-family: "Instrument Sans"; src: url("/fonts/InstrumentSans-400.ttf") format("truetype"); font-weight: 400; font-display: swap; }
        @font-face { font-family: "Instrument Sans"; src: url("/fonts/InstrumentSans-600.ttf") format("truetype"); font-weight: 600; font-display: swap; }
        @font-face { font-family: "Bitter"; src: url("/fonts/Bitter-600.ttf") format("truetype"); font-weight: 600; font-display: swap; }
        :root { --navy: #0E1A4F; --violet: #4A22B8; --violet-2: #7B5CF0; --text: #2E3354; --muted: #646985; --line: #E6E4EF; --tint: #F7F5FF; --r-ctl: 8px; }
        body { margin: 0; font-family: "Instrument Sans", system-ui, sans-serif; font-size: 18px; line-height: 1.6; color: var(--text); background: #fff; }
        header { border-bottom: 1px solid var(--line); }
        header .in, main { max-width: 42rem; margin: 0 auto; padding: 0 20px; }
        header .in { display: flex; justify-content: space-between; align-items: center; height: 64px; }
        header a.back { color: var(--violet); text-decoration: none; font-weight: 600; }
        main { padding-top: 24px; padding-bottom: 48px; }
        h1, h2 { font-family: "Bitter", Georgia, serif; font-weight: 600; color: var(--navy); line-height: 1.25; }
        h1 { font-size: 28px; margin: 0 0 6px; }
        h2 { font-size: 20px; margin: 28px 0 6px; }
        .muted { color: var(--muted); font-size: 16px; margin: 0; }
        ul { padding-left: 24px; margin: 0; }
        p { margin: 0; }
    </style>
    @include('partials.lang-style')
</head>
<body>
<header>
    <div class="in">
        <a class="back" href="{{ $homeUrl }}">← {{ __('privacy.back') }}</a>
        @include('partials.lang-switch')
    </div>
</header>
<main>
    <h1>{{ __('privacy.heading') }}</h1>
    <p class="muted">{{ __('privacy.publisher') }}</p>

    @foreach (__('privacy.sections') as [$title, $text, $items])
        <section>
            <h2>{{ $title }}</h2>
            @if ($text)
                <p>{{ $text }}
                    @if ($loop->last)
                        {{ __('privacy.contact') }}@if ($support) {{ __('privacy.contact_at', ['number' => $support]) }}@endif.
                    @endif
                </p>
            @endif
            @if ($items)
                <ul>
                    @foreach ($items as $item)
                        <li>{{ $item }}</li>
                    @endforeach
                </ul>
            @endif
        </section>
    @endforeach
</main>
</body>
</html>
