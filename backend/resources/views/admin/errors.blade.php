@extends('admin.layout')
@section('title', "Erreurs de l'app")
@section('content')
<div class="flex flex-wrap items-baseline justify-between gap-2 mb-4">
    <h1 class="text-2xl font-bold">Erreurs de l'app</h1>
    <nav class="flex gap-3 text-sm">
        @foreach ([1 => '24 h', 7 => '7 jours', 30 => '30 jours'] as $d => $label)
            <a href="{{ route('admin.errors', ['jours' => $d]) }}" class="{{ $d === $days ? 'font-bold underline' : 'text-indigo-700' }}">{{ $label }}</a>
        @endforeach
    </nav>
</div>
<p class="text-sm text-gray-600 mb-4">Envoyées par les téléphones dès qu'ils ont du réseau, gardées 30 jours. Une ligne = une même erreur ; ouvrez-la pour voir la pile d'appels et les derniers écrans visités.</p>
@if ($groups->isEmpty())
    <p class="bg-white rounded shadow p-4">Aucune erreur sur la période.</p>
@else
<div class="overflow-x-auto bg-white rounded shadow">
<table class="w-full text-sm">
    <thead class="bg-gray-100 text-left"><tr>
        <th class="p-2">Erreur</th><th class="p-2">Écran</th><th class="p-2 text-right">Fois</th><th class="p-2 text-right">Comptes</th><th class="p-2">Version</th><th class="p-2">Dernière</th>
    </tr></thead>
    <tbody>
    @foreach ($groups as $g)
        <tr class="border-t align-top">
            <td class="p-2"><span class="text-xs rounded bg-gray-100 px-1">{{ $g->kind }}</span>
                <a class="text-indigo-700 underline" href="{{ route('admin.error', $g->fingerprint) }}">{{ \Illuminate\Support\Str::limit($g->message, 140) }}</a></td>
            <td class="p-2">{{ $g->screen ?? '—' }}</td>
            <td class="p-2 text-right font-semibold">{{ $g->total }}</td>
            <td class="p-2 text-right">{{ $g->users }}</td>
            <td class="p-2">{{ $g->app_version ?? '—' }}</td>
            <td class="p-2 whitespace-nowrap">{{ \Illuminate\Support\Carbon::parse($g->last_at)->timezone('Africa/Douala')->format('d/m H:i') }}</td>
        </tr>
    @endforeach
    </tbody>
</table>
</div>
@endif
@endsection
