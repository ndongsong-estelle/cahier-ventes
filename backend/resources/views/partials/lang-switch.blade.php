{{-- Menu déroulant de langue (sans dépendance) : la même page dans l'autre langue. --}}
<details class="lang">
    <summary aria-label="{{ __('site.lang_label') }}">
        <svg class="globe" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a14 14 0 0 1 0 18M12 3a14 14 0 0 0 0 18"/></svg>
        <span>{{ strtoupper(app()->getLocale()) }}</span>
        <svg class="chev" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><path d="m6 9 6 6 6-6"/></svg>
    </summary>
    <ul role="list">
        @foreach ($alternates as $code => $url)
            <li><a href="{{ $url }}" hreflang="{{ $code }}" lang="{{ $code }}" @if ($code === app()->getLocale()) aria-current="true" @endif>{{ __('site.lang_name', [], $code) }}</a></li>
        @endforeach
    </ul>
</details>
<script>
    // Ferme le menu au clic ailleurs ou avec Échap.
    document.addEventListener('click', e => document.querySelectorAll('details.lang[open]').forEach(d => d.contains(e.target) || d.removeAttribute('open')));
    document.addEventListener('keydown', e => e.key === 'Escape' && document.querySelectorAll('details.lang[open]').forEach(d => d.removeAttribute('open')));
</script>
