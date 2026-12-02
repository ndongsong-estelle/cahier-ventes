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
        // Séparateur de milliers selon la langue de l'app : 15 000 FCFA / 15,000 FCFA.
        $thousands = app()->getLocale() === 'en' ? ',' : "\u{00A0}";

        return ($amount < 0 ? '-' : '').number_format(abs($amount), 0, '.', $thousands)."\u{00A0}FCFA";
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
        $pdf->text(__('Reçu :number', ['number' => $sale->number]), $left, 15, true, 'left', self::VIOLET);
        $pdf->down(16);
        $pdf->text(__('Date : :date', ['date' => $sale->sold_at->timezone('Africa/Douala')->format('d/m/Y H:i')]), $left, 10, false, 'left', self::MUTED);
        if ($sale->customer) {
            $pdf->down(14);
            $pdf->text(__('Client : :name', ['name' => $sale->customer->name.($sale->customer->phone ? ' ('.$sale->customer->phone.')' : '')]), $left, 10, false, 'left', self::MUTED);
        }
        if ($sale->status === Sale::CANCELLED) {
            $pdf->down(16);
            $pdf->text(__('Vente annulée : :reason', ['reason' => $sale->cancel_reason]), $left, 11, true, 'left', self::CORAL);
        }

        $pdf->down(26);
        $pdf->text(__('Article'), $left, 10, true);
        $pdf->text(__('Qté'), $right - 200, 10, true, 'right');
        $pdf->text(__('Prix'), $right - 110, 10, true, 'right');
        $pdf->text(__('Total'), $right, 10, true, 'right');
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
        // [libellé, montant, gras, rôle] : le rôle choisit taille et couleur, quelle que soit la langue.
        $rows = [[__('Sous-total'), self::fcfa($sale->gross), false, null]];
        if ($sale->discount > 0) {
            $label = $sale->discount_type === 'percent' ? __('Remise (:value %)', ['value' => $sale->discount_value]) : __('Remise');
            $rows[] = [$label, '- '.self::fcfa($sale->discount), false, null];
        }
        $rows[] = [__('Total'), self::fcfa($sale->net), true, 'total'];
        $rows[] = [__('Payé'), self::fcfa($paid), false, null];
        $rows[] = [__('Reste à payer'), self::fcfa($remaining), $remaining > 0, 'remaining'];
        foreach ($rows as [$label, $value, $bold, $role]) {
            $pdf->down($bold ? 20 : 16);
            $size = $role === 'total' ? 13 : 10;
            $color = $role === 'remaining' && $remaining > 0 ? self::CORAL : ($role === 'total' ? self::NAVY : [0.18, 0.2, 0.33]);
            $pdf->text($label, $right - 220, $size, $bold, 'left', $color);
            $pdf->text($value, $right, $size, $bold, 'right', $color);
        }

        $pdf->down(48);
        $pdf->text(__('Merci pour votre achat !'), SimplePdf::WIDTH / 2, 11, false, 'center', self::NAVY);
        $pdf->down(18);
        $pdf->text(__('Sellam Now, par Ladons'), SimplePdf::WIDTH / 2, 9, false, 'center', self::MUTED);

        return $pdf->output();
    }
}
