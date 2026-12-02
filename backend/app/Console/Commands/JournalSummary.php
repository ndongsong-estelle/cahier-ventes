<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;

/** Résumé d'une journée du journal d'utilisation : qui utilise quoi, ce qui échoue, ce qui est lent. */
class JournalSummary extends Command
{
    protected $signature = 'journal:resume {--jour= : AAAA-MM-JJ (par défaut aujourd\'hui)} {--lent=2000 : seuil de lenteur en ms}';

    protected $description = "Résumé du journal d'utilisation (storage/logs/usage-AAAA-MM-JJ.log)";

    public function handle(): int
    {
        $day = $this->option('jour') ? Carbon::parse($this->option('jour')) : now();
        $path = storage_path('logs/usage-'.$day->format('Y-m-d').'.log');
        if (! is_file($path)) {
            $this->warn("Aucun journal pour le {$day->format('d/m/Y')} ($path).");

            return self::SUCCESS;
        }

        $lines = collect(file($path, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES))
            ->map(fn ($l) => json_decode($l, true))
            ->filter(fn ($l) => is_array($l) && isset($l['message']));
        $http = $lines->where('message', 'http')->map(fn ($l) => $l['context'] ?? []);
        $events = $lines->where('message', '!=', 'http');

        $this->info("Journal du {$day->format('d/m/Y')}");
        $this->line(sprintf('Requêtes : %d · comptes actifs : %d · magasins actifs : %d',
            $http->count(),
            $http->pluck('user')->filter()->unique()->count(),
            $http->pluck('store')->filter()->unique()->count()));
        $this->line('Erreurs serveur (5xx) : '.$http->where('status', '>=', 500)->count()
            .' · refus (4xx) : '.$http->whereBetween('status', [400, 499])->count());

        $this->table(['Route', 'Appels', 'Erreurs', 'Médiane ms', 'Max ms'], $http
            ->groupBy(fn ($r) => ($r['method'] ?? '?').' '.($r['route'] ?? '?'))
            ->map(fn (Collection $g, $route) => [
                $route,
                $g->count(),
                $g->where('status', '>=', 400)->count(),
                (int) $g->pluck('ms')->median(),
                (int) $g->max('ms'),
            ])->sortByDesc(1)->take(15)->values()->all());

        $codes = $http->where('status', '>=', 400)->countBy(fn ($r) => ($r['status'] ?? '?').' '.($r['code'] ?? ''));
        if ($codes->isNotEmpty()) {
            $this->table(['Refus / erreur', 'Fois'], $codes->sortDesc()->take(10)->map(fn ($n, $k) => [$k, $n])->values()->all());
        }

        $slow = $http->where('ms', '>=', (int) $this->option('lent'));
        if ($slow->isNotEmpty()) {
            $this->warn("Requêtes lentes (≥ {$this->option('lent')} ms) : {$slow->count()}");
        }

        $byEvent = $events->countBy('message');
        if ($byEvent->isNotEmpty()) {
            $this->table(['Événement', 'Fois'], $byEvent->sortDesc()->map(fn ($n, $k) => [$k, $n])->values()->all());
        }
        $outcomes = $events->where('message', 'otp.whatsapp.message')->countBy(fn ($l) => $l['context']['outcome'] ?? '?');
        if ($outcomes->isNotEmpty()) {
            $this->line('WhatsApp : '.$outcomes->map(fn ($n, $k) => "$k $n")->implode(' · ')
                .' (no_request = WhatsApp sur un autre numéro que celui saisi, ou demande expirée)');
        }

        $versions = $http->pluck('app')->filter()->countBy();
        if ($versions->isNotEmpty()) {
            $this->line('Versions de l\'app : '.$versions->sortDesc()->map(fn ($n, $v) => "$v ($n)")->implode(', '));
        }

        return self::SUCCESS;
    }
}
