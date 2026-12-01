<?php

namespace App\Http\Controllers;

use App\Models\Product;
use App\Models\StockMovement;
use App\Services\StockService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Journal et ajustements de stock (rôle autorisé, motif obligatoire pour un ajustement). */
class StockController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = StockMovement::with('user')->orderByDesc('id')->limit(200);
        if ($request->filled('product_id')) {
            $query->where('product_id', $request->query('product_id'));
        }

        return response()->json(['movements' => $query->get()->map->toApi()]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'product_id' => 'required|uuid',
            'type' => 'required|in:in,out,adjust,track,untrack',
            'quantity' => 'nullable|integer|min:0|max:1000000',
            'reason' => 'required_if:type,adjust,out|nullable|string|max:160',
        ], ['reason.required_if' => 'Indiquez le motif.']);

        $product = Product::findOrFail($data['product_id']);
        $movement = StockService::apply($product, $data['type'], $data['quantity'] ?? null, $data['reason'] ?? null, $request->user()->id);

        return response()->json([
            'movement' => $movement->load('user')->toApi(),
            'product' => $product->fresh('category')->toApi(),
        ], 201);
    }
}
