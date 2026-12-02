<style>
    .lang { position: relative; }
    .lang summary { list-style: none; cursor: pointer; display: inline-flex; align-items: center; gap: 6px; min-height: 44px; padding: 0 12px;
                    border: 1.5px solid var(--line); border-radius: var(--r-ctl); font-weight: 600; color: var(--navy); background: #fff; }
    .lang summary::-webkit-details-marker { display: none; }
    .lang summary:hover, .lang[open] summary { border-color: var(--violet-2); }
    .lang summary svg { width: 18px; height: 18px; }
    .lang .chev { width: 14px; height: 14px; transition: transform .15s; }
    .lang[open] .chev { transform: rotate(180deg); }
    .lang ul { position: absolute; right: 0; top: calc(100% + 6px); margin: 0; padding: 6px; list-style: none; min-width: 150px;
               background: #fff; border: 1px solid var(--line); border-radius: var(--r-ctl); box-shadow: 0 10px 30px rgba(14,26,79,.14); z-index: 20; }
    .lang a { display: block; padding: 10px 12px; border-radius: 6px; color: var(--text); text-decoration: none; }
    .lang a:hover { background: var(--tint); }
    .lang a[aria-current] { color: var(--violet); font-weight: 600; }
    @media (max-width: 520px) { .lang .globe { display: none; } .lang summary { padding: 0 10px; } }
    @media (max-width: 400px) { .top .btn svg { display: none; } .top .btn { padding: 0 12px; } .top .actions { gap: 6px; } }
</style>
