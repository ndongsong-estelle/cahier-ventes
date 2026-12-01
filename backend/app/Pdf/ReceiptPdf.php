<?php

namespace App\Pdf;

use App\Models\Sale;
use App\Models\Store;
use Illuminate\Support\Facades\Storage;

/** Reçu de vente (01 §9) : magasin, numéro, date, client, lignes, remise, total, payé, reste. */
class ReceiptPdf
{
    private const NAVY = [0.055, 0.102, 0.31];

    private const VIOLET = [0.29, 0.133, 0.722];

    private const MUTED = [0.392, 0.412, 0.522];

    private const CORAL = [0.91, 0.224, 0.184];

    public static function fcfa(int $amount): string
    {
        return ($amount < 0 ? '-' : '').number_format(abs($amount), 0, ',', "\u{00A0}")."\u{00A0}FCFA";
    }

    public static function render(Sale $sale, Store $store): string
    {
        $sale->loadMissing(['items', 'payments', 'customer']);
        $pdf = new SimplePdf;
        $left = $pdf->margin;
        $right = SimplePdf::WIDTH - $pdf->margin;

        if ($store->logo_path && Storage::disk('media')->exists($store->logo_path)) {
            $pdf->jpeg((string) Storage::disk('media')->get($store->logo_path), $right - 70, $pdf->y() - 60, 70, 70);
        }
        $pdf->text($store->name, $left, 20, true, 'left', self::NAVY);
        foreach (array_filter([$store->address, $store->city, $store->phone]) as $line) {
            $pdf->down(15);
            $pdf->text($line, $left, 10, false, 'left', self::MUTED);
        }
        $pdf->down(36);
        $pdf->text('Reçu '.$sale->number, $left, 15, true, 'left', self::VIOLET);
        $pdf->down(16);
        $pdf->text('Date : '.$sale->sold_at->timezone('Africa/Douala')->format('d/m/Y H:i'), $left, 10, false, 'left', self::MUTED);
        if ($sale->customer) {
            $pdf->down(14);
            $pdf->text('Client : '.$sale->customer->name.($sale->customer->phone ? ' ('.$sale->customer->phone.')' : ''), $left, 10, false, 'left', self::MUTED);
        }
        if ($sale->status === Sale::CANCELLED) {
            $pdf->down(16);
            $pdf->text('Vente annulée : '.$sale->cancel_reason, $left, 11, true, 'left', self::CORAL);
        }

        $pdf->down(26);
        $pdf->text('Article', $left, 10, true);
        $pdf->text('Qté', $right - 200, 10, true, 'right');
        $pdf->text('Prix', $right - 110, 10, true, 'right');
        $pdf->text('Total', $right, 10, true, 'right');
        $pdf->down(6);
        $pdf->rule();
        foreach ($sale->items as $item) {
            $pdf->down(16);
            $pdf->text(mb_strimwidth($item->name, 0, 40, '…'), $left, 10);
            $pdf->text((string) $item->quantity, $right - 200, 10, false, 'right');
            $pdf->text(self::fcfa($item->unit_price), $right - 110, 10, false, 'right');
            $pdf->text(self::fcfa($item->total), $right, 10, false, 'right');
        }
        $pdf->down(8);
        $pdf->rule();

        $paid = (int) $sale->payments->sum('amount');
        $remaining = $sale->status === Sale::CANCELLED ? 0 : max(0, $sale->net - $paid);
        $rows = [['Sous-total', self::fcfa($sale->gross), false]];
        if ($sale->discount > 0) {
            $label = $sale->discount_type === 'percent' ? "Remise ({$sale->discount_value} %)" : 'Remise';
            $rows[] = [$label, '- '.self::fcfa($sale->discount), false];
        }
        $rows[] = ['Total', self::fcfa($sale->net), true];
        $rows[] = ['Payé', self::fcfa($paid), false];
        $rows[] = ['Reste à payer', self::fcfa($remaining), $remaining > 0];
        foreach ($rows as [$label, $value, $bold]) {
            $pdf->down($bold ? 20 : 16);
            $size = $label === 'Total' ? 13 : 10;
            $color = $label === 'Reste à payer' && $remaining > 0 ? self::CORAL : ($label === 'Total' ? self::NAVY : [0.18, 0.2, 0.33]);
            $pdf->text($label, $right - 220, $size, $bold, 'left', $color);
            $pdf->text($value, $right, $size, $bold, 'right', $color);
        }

        $pdf->down(48);
        $pdf->text('Merci pour votre achat !', SimplePdf::WIDTH / 2, 11, false, 'center', self::NAVY);
        $pdf->down(18);
        $pdf->text('Sellam Now, par Ladons', SimplePdf::WIDTH / 2, 9, false, 'center', self::MUTED);

        return $pdf->output();
    }
}
