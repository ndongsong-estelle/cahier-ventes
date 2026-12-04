@extends('admin.layout')
@section('title', 'Réglages')
@section('content')
<h1 class="text-2xl font-bold mb-4">Vérification du numéro</h1>
<form method="post" action="{{ route('admin.settings.save') }}" class="bg-white rounded shadow p-4 space-y-3 max-w-xl">
    @csrf
    <label class="flex gap-2 items-center"><input type="hidden" name="whatsapp_enabled" value="0"><input type="checkbox" name="whatsapp_enabled" value="1" @checked($whatsapp)> WhatsApp (message envoyé par l'utilisateur)</label>
    <label class="flex gap-2 items-center"><input type="hidden" name="sms_enabled" value="0"><input type="checkbox" name="sms_enabled" value="1" @checked($sms)> SMS (code reçu)</label>
    <div class="rounded bg-yellow-50 p-3 text-sm">
        Les deux décochés = mode sans vérification : numéro + code secret de 4 chiffres. Le numéro est vérifié plus tard :
        relance dans l'app à {{ config('pilote.verify_remind_after') }} ventes, nouvelles ventes en attente à
        {{ config('pilote.verify_block_after') }} ; le commerçant vous écrit sur WhatsApp et vous validez dans le
        <a class="underline" href="{{ route('admin.index') }}#a-verifier">tableau de bord</a>.
        @error('confirm_unverified')<p class="text-red-700 font-semibold">{{ $message }}</p>@enderror
        <label class="flex gap-2 items-center mt-2"><input type="checkbox" name="confirm_unverified" value="1"> Je confirme : les nouveaux comptes ne seront plus vérifiés.</label>
    </div>
    <p class="text-sm text-gray-600">Pilote : {{ $driver }} @if ($driver === 'log') (codes dans laravel.log, interdit en production) @endif · effet en moins d'une minute.</p>
    <button class="bg-green-700 text-white rounded px-4 py-2">Enregistrer</button>
</form>
@endsection
