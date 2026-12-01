<?php

namespace App\Console\Commands;

use App\Services\DashboardStats;
use Illuminate\Console\Command;

class PiloteResume extends Command
{
    protected $signature = 'pilote:resume';

    protected $description = 'Affiche le tableau des magasins dans le terminal';

    public function handle(): int
    {
        $stats = new DashboardStats;
        $s = $stats->summary();
        $this->line("Magasins : {$s['stores']} · comptes : {$s['accounts']} · actifs aujourd'hui : {$s['active_today']} · actifs 7 jours : {$s['active_7d']}");
        $this->table(
            ['Magasin', 'Numéro', 'Créé', 'Personnes', 'Abonnement', 'Ventes 7 j', 'Ventes', 'Articles', 'Clients', 'Dernière vente'],
            array_map(fn ($r) => [
                ($r['inactive'] ? '· ' : '').$r['store'], $r['phone'], $r['created'], $r['members'],
                $r['plan'].($r['blocked'] ? ' (bloqué)' : ''), $r['sales_7d'], $r['sales_total'], $r['products'], $r['customers'],
                $r['last_sale'] ?? '—',
            ], $stats->rows()),
        );

        return self::SUCCESS;
    }
}
