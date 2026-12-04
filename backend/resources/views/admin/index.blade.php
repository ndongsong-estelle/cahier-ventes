@extends('admin.layout')
@section('content')
<div class="grid grid-cols-2 md:grid-cols-5 gap-4 mb-6">
    <div class="bg-white rounded shadow p-4"><div class="text-3xl font-bold">{{ $summary['stores'] }}</div>magasins</div>
    <div class="bg-white rounded shadow p-4"><div class="text-3xl font-bold">{{ $summary['accounts'] }}</div>comptes</div>
    <div class="bg-white rounded shadow p-4"><div class="text-3xl font-bold">{{ $summary['active_today'] }}</div>actifs aujourd'hui</div>
    <div class="bg-white rounded shadow p-4"><div class="text-3xl font-bold">{{ $summary['active_7d'] }}</div>actifs 7 jours</div>
    <div class="bg-white rounded shadow p-4"><div class="text-3xl font-bold">{{ $summary['unverified'] }}</div>numéros non vérifiés</div>
</div>
@php
    // Numéros à vérifier : propriétaires non vérifiés, ceux qui vendent le plus en premier.
    $digits = preg_replace('/\D+/', '', (string) request('numero'));
    $toVerify = collect($rows)->reject(fn ($r) => $r['verified'] || ! $r['owner_id'])
        ->when($digits !== '', fn ($c) => $c->filter(fn ($r) => str_contains(preg_replace('/\D+/', '', (string) $r['phone']), $digits)))
        ->sortByDesc('sales_total');
@endphp
<section class="bg-white rounded shadow p-4 mb-6" id="a-verifier">
    <h2 class="text-lg font-bold mb-1">Numéros à vérifier</h2>
    <p class="text-sm text-gray-600 mb-3">Un commerçant vous écrit sur WhatsApp « Valider mon compte Sellam Now » : vérifiez que le message vient
        bien du numéro du compte, puis touchez « Vérifier ». Relance dans l'app à {{ config('pilote.verify_remind_after') }} ventes,
        nouvelles ventes en attente à {{ config('pilote.verify_block_after') }}.</p>
    <form method="get" action="{{ route('admin.index') }}#a-verifier" class="flex gap-2 mb-3">
        <input name="numero" value="{{ request('numero') }}" inputmode="numeric" placeholder="Derniers chiffres du numéro" class="border rounded px-3 py-2 w-64">
        <button class="bg-indigo-700 text-white rounded px-4 py-2">Chercher</button>
    </form>
    @forelse ($toVerify->take(50) as $r)
        <div class="flex flex-wrap items-center justify-between gap-2 border-t py-2">
            <div><b>{{ $r['phone'] }}</b> · {{ $r['store'] }} · {{ $r['sales_total'] }} ventes
                @if ($r['sales_total'] >= config('pilote.verify_block_after'))<span class="rounded bg-red-100 px-1 text-xs">Ventes en attente</span>
                @elseif ($r['sales_total'] >= config('pilote.verify_remind_after'))<span class="rounded bg-orange-100 px-1 text-xs">Relancé</span>@endif
            </div>
            <form method="post" action="{{ route('admin.verified', $r['owner_id']) }}">@csrf
                <button class="bg-blue-700 text-white rounded px-3 py-1">Vérifier</button>
            </form>
        </div>
    @empty
        <p class="text-sm text-gray-600">{{ $digits !== '' ? 'Aucun compte non vérifié avec ce numéro.' : 'Tous les numéros sont vérifiés.' }}</p>
    @endforelse
</section>
<div class="overflow-x-auto bg-white rounded shadow">
<table class="min-w-full text-sm">
    <thead class="bg-gray-100 text-left">
    <tr>
        <th class="p-2">Magasin</th><th class="p-2">Numéro</th><th class="p-2">Créé le</th><th class="p-2">Personnes</th>
        <th class="p-2">Abonnement</th><th class="p-2">Ventes 7 j</th><th class="p-2">Ventes</th><th class="p-2">Articles</th>
        <th class="p-2">Clients</th><th class="p-2">Dernière vente</th>
    </tr>
    </thead>
    <tbody>
    @forelse ($rows as $r)
        <tr class="border-t {{ $r['inactive'] ? 'bg-gray-200 text-gray-500' : '' }}">
            <td class="p-2">@if ($r['owner_id'])<a class="underline" href="{{ route('admin.account', $r['owner_id']) }}">{{ $r['store'] }}</a>@else{{ $r['store'] }}@endif</td>
            <td class="p-2 whitespace-nowrap">{{ $r['phone'] }} @unless ($r['verified'])<span class="rounded bg-orange-100 px-1 text-xs">Numéro non vérifié</span>@endunless</td>
            <td class="p-2 whitespace-nowrap">{{ $r['created'] }}</td>
            <td class="p-2">{{ $r['members'] }}</td>
            <td class="p-2">{{ $r['plan'] }}{{ $r['blocked'] ? ' · bloqué' : '' }}</td>
            <td class="p-2">{{ $r['sales_7d'] }}</td>
            <td class="p-2">{{ $r['sales_total'] }}</td>
            <td class="p-2">{{ $r['products'] }}</td>
            <td class="p-2">{{ $r['customers'] }}</td>
            <td class="p-2 whitespace-nowrap">{{ $r['last_sale'] ?? '—' }}</td>
        </tr>
    @empty
        <tr><td class="p-4" colspan="10">Pas encore de magasin.</td></tr>
    @endforelse
    </tbody>
</table>
</div>
<p class="mt-2 text-sm text-gray-600">Ligne grise : aucune vente depuis 3 jours. Le tableau ne montre que des nombres, jamais les montants ni le détail des ventes.</p>
@endsection
