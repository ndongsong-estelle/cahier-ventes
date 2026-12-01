<?php

namespace App\Http\Controllers;

use App\Models\Sale;
use App\Pdf\ReceiptPdf;
use App\Support\CurrentStore;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Reçu PDF d'une vente : accès contrôlé (magasin + rôle), jamais public. */
class InvoiceController extends Controller
{
    public function pdf(Request $request, string $id): Response
    {
        $query = Sale::query();
        if (! CurrentStore::can('sales.view_all')) {
            $query->where('user_id', $request->user()->id);
        }
        $sale = $query->findOrFail($id);

        return response(ReceiptPdf::render($sale, CurrentStore::get()), 200, [
            'Content-Type' => 'application/pdf',
            'Content-Disposition' => 'inline; filename="recu-'.$sale->number.'.pdf"',
            'Cache-Control' => 'private, no-store',
        ]);
    }
}
