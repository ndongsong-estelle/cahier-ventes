@extends('admin.layout')
@section('title', "Erreur de l'app")
@section('content')
<a href="{{ route('admin.errors') }}" class="text-indigo-700 underline text-sm">← Toutes les erreurs</a>
<h1 class="text-xl font-bold my-3 break-words">{{ $latest->message }}</h1>
<div class="grid md:grid-cols-2 gap-4">
    <section class="bg-white rounded shadow p-4">
        <h2 class="font-bold mb-2">Dernière fois</h2>
        <dl class="text-sm grid grid-cols-[auto_1fr] gap-x-3 gap-y-1">
            <dt class="text-gray-600">Quand</dt><dd>{{ $latest->occurred_at->timezone('Africa/Douala')->format('d/m/Y H:i:s') }}</dd>
            <dt class="text-gray-600">Type</dt><dd>{{ $latest->kind }}</dd>
            <dt class="text-gray-600">Écran</dt><dd>{{ $latest->screen ?? '—' }}</dd>
            <dt class="text-gray-600">App</dt><dd>{{ $latest->app_version ?? '—' }} · {{ $latest->platform ?? '—' }} · {{ $latest->locale ?? '—' }}</dd>
            <dt class="text-gray-600">Compte</dt><dd>@if ($latest->user)<a class="text-indigo-700 underline" href="{{ route('admin.account', $latest->user) }}">{{ $latest->user->phone }}</a>@else avant connexion @endif</dd>
            <dt class="text-gray-600">Requête</dt><dd class="font-mono text-xs">{{ $latest->request_id ?? '—' }}</dd>
        </dl>
        @if ($latest->request_id)
            <p class="text-xs text-gray-600 mt-2">Sur le serveur : <code>grep {{ $latest->request_id }} storage/logs/*.log</code></p>
        @endif
    </section>
    <section class="bg-white rounded shadow p-4">
        <h2 class="font-bold mb-2">Avant l'erreur</h2>
        <ol class="text-sm list-decimal pl-5">
            @forelse ($latest->breadcrumbs ?? [] as $crumb)
                <li>{{ $crumb }}</li>
            @empty
                <li class="list-none text-gray-600">Rien d'enregistré.</li>
            @endforelse
        </ol>
    </section>
</div>
<section class="bg-white rounded shadow p-4 mt-4">
    <h2 class="font-bold mb-2">Pile d'appels</h2>
    <pre class="text-xs overflow-x-auto whitespace-pre">{{ $latest->stack ?? '—' }}</pre>
</section>
<section class="bg-white rounded shadow p-4 mt-4">
    <h2 class="font-bold mb-2">{{ $occurrences->count() }} dernières fois</h2>
    <ul class="text-sm">
        @foreach ($occurrences as $o)
            <li>{{ $o->occurred_at->timezone('Africa/Douala')->format('d/m H:i') }} · {{ $o->app_version }} · {{ $o->user?->phone ?? 'avant connexion' }}</li>
        @endforeach
    </ul>
</section>
@endsection
