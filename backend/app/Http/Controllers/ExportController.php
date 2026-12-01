<?php

namespace App\Http\Controllers;

use App\Models\Customer;
use App\Models\Payment;
use App\Models\Sale;
use App\Pdf\ReceiptPdf;
use App\Pdf\SimplePdf;
use App\Services\DebtService;
use App\Support\CurrentStore;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Symfony\Component\HttpFoundation\Response;

/** Exports du propriétaire : ventes, paiements, dettes (CSV pour Excel) et récapitulatif PDF. */
class ExportController extends Controller
{
    private const METHODS = ['cash' => 'Espèces', 'orange_money' => 'Orange Money', 'mtn_momo' => 'MTN Mobile Money', 'transfer' => 'Virement', 'other' => 'Autre'];

    private const STATUS = ['PAID' => 'Payée', 'PARTIALLY_PAID' => 'Payée en partie', 'UNPAID' => 'Non payée', 'CANCELLED' => 'Annulée'];

    public function csv(Request $request, string $type): Response
    {
        [$from, $to] = $this->period($request);
        $rows = match ($type) {
            'sales' => $this->sales($from, $to),
            'payments' => $this->payments($from, $to),
            'debts' => $this->debts(),
            default => abort(404),
        };
        // UTF-8 avec BOM et « ; » : Excel en français l'ouvre directement, accents compris.
        $out = "\xEF\xBB\xBF";
        foreach ($rows as $row) {
            $out .= implode(';', array_map([$this, 'cell'], $row))."\r\n";
        }
        $name = ['sales' => 'ventes', 'payments' => 'paiements', 'debts' => 'dettes'][$type].'-'.$from->format('Y-m-d').'.csv';

        return response($out, 200, [
            'Content-Type' => 'text/csv; charset=UTF-8',
            'Content-Disposition' => 'attachment; filename="'.$name.'"',
            'Cache-Control' => 'private, no-store',
        ]);
    }

    public function summary(Request $request): Response
    {
        [$from, $to] = $this->period($request);
        $store = CurrentStore::get();
        $sales = Sale::where('status', '!=', Sale::CANCELLED)->whereBetween('sold_at', [$from, $to]);
        $net = (int) (clone $sales)->sum('net');
        $count = (clone $sales)->count();
        $collected = (int) Payment::whereBetween('paid_at', [$from, $to])->sum('amount');
        $debts = (int) DebtService::balances()->sum('balance');

        $pdf = new SimplePdf;
        $l = $pdf->margin;
        $r = SimplePdf::WIDTH - $pdf->margin;
        $pdf->text($store->name, $l, 20, true, 'left', [0.055, 0.102, 0.31]);
        $pdf->down(22);
        $pdf->text('Récapitulatif du '.$from->timezone(DashboardController::TZ)->format('d/m/Y').' au '.$to->timezone(DashboardController::TZ)->format('d/m/Y'), $l, 12, false, 'left', [0.392, 0.412, 0.522]);
        $pdf->down(30);
        foreach ([
            ['Ventes (nettes)', ReceiptPdf::fcfa($net)],
            ['Nombre de ventes', (string) $count],
            ['Encaissé', ReceiptPdf::fcfa($collected)],
            ['Dettes restantes (à ce jour)', ReceiptPdf::fcfa($debts)],
        ] as [$label, $value]) {
            $pdf->text($label, $l, 12);
            $pdf->text($value, $r, 12, true, 'right');
            $pdf->down(20);
        }
        $pdf->down(10);
        $pdf->rule();
        $pdf->down(20);
        $pdf->text('Ventes de la période', $l, 12, true);
        foreach ($this->sales($from, $to) as $i => $row) {
            if ($i === 0) {
                continue;
            }
            $pdf->down(15);
            $pdf->text($row[0].'  '.$row[1].'  '.($row[2] ?: '—'), $l, 9);
            $pdf->text($row[6].' FCFA · '.$row[9], $r, 9, false, 'right');
        }
        $pdf->down(30);
        $pdf->text('Sellam Now, par Ladons', SimplePdf::WIDTH / 2, 9, false, 'center', [0.392, 0.412, 0.522]);

        return response($pdf->output(), 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'attachment; filename="recapitulatif-'.$from->format('Y-m-d').'.pdf"',
            'Cache-Control' => 'private, no-store',
        ]);
    }

    /** @return array{Carbon, Carbon} période (mois en cours par défaut), en heure de Douala */
    private function period(Request $request): array
    {
        $data = $request->validate(['from' => 'nullable|date', 'to' => 'nullable|date|after_or_equal:from']);
        $now = now(DashboardController::TZ);
        $from = isset($data['from']) ? Carbon::parse($data['from'], DashboardController::TZ)->startOfDay() : $now->copy()->startOfMonth();
        $to = isset($data['to']) ? Carbon::parse($data['to'], DashboardController::TZ)->endOfDay() : $now->copy()->endOfMonth();

        return [$from->utc(), $to->utc()];
    }

    private function sales(Carbon $from, Carbon $to): array
    {
        $rows = [['Numéro', 'Date', 'Client', 'Vendeur', 'Brut', 'Remise', 'Net', 'Payé', 'Reste', 'Statut']];
        Sale::with(['customer', 'user', 'payments'])->whereBetween('sold_at', [$from, $to])->orderBy('sold_at')->get()
            ->each(function (Sale $s) use (&$rows) {
                $paid = (int) $s->payments->sum('amount');
                $rows[] = [
                    $s->number, $s->sold_at->timezone(DashboardController::TZ)->format('d/m/Y H:i'), $s->customer?->name ?? '',
                    $s->user?->name ?? $s->user?->phone ?? '', $s->gross, $s->discount, $s->net, $paid,
                    $s->status === Sale::CANCELLED ? 0 : max(0, $s->net - $paid), self::STATUS[$s->status] ?? $s->status,
                ];
            });

        return $rows;
    }

    private function payments(Carbon $from, Carbon $to): array
    {
        $rows = [['Date', 'Vente', 'Client', 'Montant', 'Moyen', 'Type']];
        Payment::with(['sale'])->whereBetween('paid_at', [$from, $to])->orderBy('paid_at')->get()
            ->each(function (Payment $p) use (&$rows) {
                $rows[] = [
                    $p->paid_at->timezone(DashboardController::TZ)->format('d/m/Y H:i'), $p->sale?->number ?? '',
                    $p->customer_id ? (Customer::find($p->customer_id)?->name ?? '') : '', $p->amount,
                    self::METHODS[$p->method] ?? $p->method, $p->amount < 0 ? 'Remboursement' : 'Paiement',
                ];
            });

        return $rows;
    }

    private function debts(): array
    {
        $rows = [['Client', 'Téléphone', 'Doit', 'Depuis']];
        $balances = DebtService::balances()->filter(fn ($b) => $b['balance'] > 0)->sortByDesc('balance');
        $customers = Customer::whereIn('id', $balances->keys()->all())->get()->keyBy('id');
        foreach ($balances as $id => $b) {
            $rows[] = [$customers[$id]->name, $customers[$id]->phone ?? '', $b['balance'],
                $b['since'] ? Carbon::parse($b['since'])->timezone(DashboardController::TZ)->format('d/m/Y') : ''];
        }

        return $rows;
    }

    private function cell(mixed $v): string
    {
        $v = (string) $v;

        return preg_match('/[;"\r\n]/', $v) ? '"'.str_replace('"', '""', $v).'"' : $v;
    }
}
