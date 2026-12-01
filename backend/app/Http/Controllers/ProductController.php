<?php

namespace App\Http\Controllers;

use App\Models\Category;
use App\Models\Product;
use App\Services\StockService;
use App\Support\ApiError;
use App\Support\CurrentStore;
use App\Support\Media;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Articles (01 §3, §11). Le stock ne change jamais ici, sauf le stock initial à la création. */
class ProductController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = Product::with('category')->whereNull('archived_at')->orderBy('name');
        if ($search = trim((string) $request->query('search'))) {
            $query->where(fn ($q) => $q->where('name', 'like', "%$search%")->orWhere('sku', 'like', "%$search%"));
        }
        if ($request->filled('category_id')) {
            $query->where('category_id', $request->integer('category_id'));
        }
        if ($request->boolean('alerts')) {
            $query->where('track_stock', true)->where(fn ($q) => $q->where('stock_quantity', '<=', 0)
                ->orWhere(fn ($q) => $q->whereNotNull('low_stock_threshold')->whereColumn('stock_quantity', '<=', 'low_stock_threshold')));
        }

        return response()->json(['products' => $query->get()->map->toApi()]);
    }

    public function show(string $id): JsonResponse
    {
        return response()->json(['product' => Product::with('category')->findOrFail($id)->toApi()]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate(['id' => 'required|uuid'] + $this->rules());

        // Idempotence : l'app renvoie le même UUID si la première réponse s'est perdue.
        $existing = Product::withoutGlobalScope('store')->find($data['id']);
        if ($existing) {
            return $existing->store_id === CurrentStore::id()
                ? response()->json(['product' => $existing->load('category')->toApi()])
                : ApiError::make('id_taken', 'Identifiant déjà utilisé.', 409);
        }

        $product = DB::transaction(function () use ($data, $request) {
            $quantity = $data['stock_quantity'] ?? null;
            $product = Product::create([
                'id' => $data['id'],
                'name' => trim($data['name']),
                'selling_price' => $data['selling_price'],
                // Champ vide = non suivi ; jamais transformé en 0.
                'track_stock' => $quantity !== null,
                'stock_quantity' => $quantity,
                'category_id' => $this->category($data),
                'sku' => $data['sku'] ?? null,
                'description' => $data['description'] ?? null,
                'low_stock_threshold' => $quantity !== null ? ($data['low_stock_threshold'] ?? null) : null,
                'purchase_price' => CurrentStore::can('purchase_price') ? ($data['purchase_price'] ?? null) : null,
                'created_by' => $request->user()->id,
            ]);
            StockService::initial($product, $request->user()->id);

            return $product;
        });

        return response()->json(['product' => $product->load('category')->toApi()], 201);
    }

    public function update(Request $request, string $id): JsonResponse
    {
        $product = Product::findOrFail($id);
        $data = $request->validate(array_map(fn ($r) => 'sometimes|'.$r, $this->rules(withStock: false)));

        $fields = array_intersect_key($data, array_flip(['name', 'selling_price', 'sku', 'description']));
        if (array_key_exists('category_id', $data) || array_key_exists('category_name', $data)) {
            $fields['category_id'] = $this->category($data);
        }
        if (array_key_exists('low_stock_threshold', $data)) {
            $fields['low_stock_threshold'] = $product->track_stock ? $data['low_stock_threshold'] : null;
        }
        if (array_key_exists('purchase_price', $data) && CurrentStore::can('purchase_price')) {
            $fields['purchase_price'] = $data['purchase_price'];
        }
        if (isset($fields['name'])) {
            $fields['name'] = trim($fields['name']);
        }
        $product->update($fields);

        return response()->json(['product' => $product->fresh('category')->toApi()]);
    }

    public function photo(Request $request, string $id): JsonResponse
    {
        $product = Product::findOrFail($id);
        $request->validate(['photo' => 'required|'.Media::RULE]);
        $old = $product->photo_path;
        $product->forceFill(['photo_path' => Media::store($request->file('photo'), "products/{$product->store_id}")])->save();
        Media::delete($old);

        return response()->json(['product' => $product->load('category')->toApi()]);
    }

    public function archive(string $id): JsonResponse
    {
        Product::findOrFail($id)->forceFill(['archived_at' => now()])->save();

        return response()->json(['ok' => true]);
    }

    public function categories(): JsonResponse
    {
        return response()->json(['categories' => Category::orderBy('name')->get(['id', 'name'])]);
    }

    private function rules(bool $withStock = true): array
    {
        return [
            'name' => 'required|string|min:1|max:120',
            'selling_price' => 'required|integer|min:1|max:1000000000',
            'purchase_price' => 'nullable|integer|min:0|max:1000000000',
            'category_id' => 'nullable|integer',
            'category_name' => 'nullable|string|max:60',
            'sku' => 'nullable|string|max:60',
            'description' => 'nullable|string|max:2000',
            'low_stock_threshold' => 'nullable|integer|min:0|max:1000000',
        ] + ($withStock ? ['stock_quantity' => 'nullable|integer|min:0|max:1000000'] : []);
    }

    private function category(array $data): ?int
    {
        if (! empty($data['category_name'])) {
            return Category::firstOrCreate(['store_id' => CurrentStore::id(), 'name' => trim($data['category_name'])])->id;
        }
        if (! empty($data['category_id'])) {
            return Category::findOrFail($data['category_id'])->id;
        }

        return null;
    }
}
