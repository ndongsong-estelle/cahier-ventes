import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/db/settings_store.dart';
import '../../core/providers.dart';
import 'product.dart';

class StockMove {
  const StockMove({
    required this.type,
    required this.quantity,
    this.quantityAfter,
    this.reason,
    this.who,
    this.at,
  });

  factory StockMove.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map?;
    return StockMove(
      type: j['type'] as String,
      quantity: (j['quantity'] as num).toInt(),
      quantityAfter: (j['quantity_after'] as num?)?.toInt(),
      reason: j['reason'] as String?,
      who: (user?['name'] ?? user?['phone']) as String?,
      at: DateTime.tryParse('${j['created_at']}'),
    );
  }

  final String type;
  final int quantity;
  final int? quantityAfter;
  final String? reason;
  final String? who;
  final DateTime? at;
}

/// /products, /stock/movements, /categories (01 §3, §11).
class ProductsApi {
  ProductsApi(this.api, this.settings);
  final ApiClient api;
  final SettingsStore settings;

  static const cacheKey = 'cache_products';

  /// Liste du serveur, gardée en cache ; sans réseau, la dernière liste connue.
  Future<({List<Product> items, bool offline})> list({String search = ''}) async {
    try {
      final r = await api.get(
        search.isEmpty
            ? '/products'
            : '/products?search=${Uri.encodeQueryComponent(search)}',
      );
      final raw = (r['products'] as List? ?? const []);
      if (search.isEmpty) await settings.set(cacheKey, jsonEncode(raw));
      return (
        items: [for (final p in raw) Product.fromJson(p as Map<String, dynamic>)],
        offline: false,
      );
    } on ApiException catch (e) {
      if (!e.isNetwork) rethrow;
      final cached = await settings.get(cacheKey);
      final all = cached == null
          ? <Product>[]
          : [
              for (final p in jsonDecode(cached) as List)
                Product.fromJson(p as Map<String, dynamic>),
            ];
      final q = search.toLowerCase();
      return (
        items: q.isEmpty
            ? all
            : all.where((p) => p.name.toLowerCase().contains(q)).toList(),
        offline: true,
      );
    }
  }

  Future<Product> get(String id) async =>
      Product.fromJson((await api.get('/products/$id'))['product'] as Map<String, dynamic>);

  Future<Product> create(Map<String, dynamic> body) async =>
      Product.fromJson((await api.post('/products', body))['product'] as Map<String, dynamic>);

  Future<Product> update(String id, Map<String, dynamic> body) async =>
      Product.fromJson((await api.put('/products/$id', body))['product'] as Map<String, dynamic>);

  Future<Product> uploadPhoto(String id, String path) async => Product.fromJson(
    (await api.upload('/products/$id/photo', field: 'photo', filePath: path))['product']
        as Map<String, dynamic>,
  );

  /// type : in | out | adjust | track | untrack
  Future<Product> move(
    String productId,
    String type, {
    int? quantity,
    String? reason,
  }) async {
    final r = await api.post('/stock/movements', {
      'product_id': productId,
      'type': type,
      'quantity': ?quantity,
      'reason': ?reason,
    });
    return Product.fromJson(r['product'] as Map<String, dynamic>);
  }

  Future<List<StockMove>> moves(String productId) async {
    final r = await api.get('/stock/movements?product_id=$productId');
    return [
      for (final m in (r['movements'] as List? ?? const []))
        StockMove.fromJson(m as Map<String, dynamic>),
    ];
  }

  Future<List<String>> categories() async {
    final r = await api.get('/categories');
    return [
      for (final c in (r['categories'] as List? ?? const []))
        (c as Map)['name'] as String,
    ];
  }
}

final productsApiProvider = Provider<ProductsApi>(
  (ref) => ProductsApi(
    ref.watch(apiClientProvider),
    ref.watch(settingsStoreProvider),
  ),
);

/// Texte de recherche de l'écran Articles.
final productSearchProvider = NotifierProvider<ValueController<String>, String>(
  () => ValueController<String>(''),
);

final productsProvider =
    FutureProvider.autoDispose<({List<Product> items, bool offline})>(
      (ref) => ref
          .watch(productsApiProvider)
          .list(search: ref.watch(productSearchProvider)),
    );

final productProvider = FutureProvider.autoDispose.family<Product, String>(
  (ref, id) => ref.watch(productsApiProvider).get(id),
);
