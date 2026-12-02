import '../../l10n/strings.dart';
import '../../l10n/s_products.dart';
/// Article Sellam (lu depuis l'API). Trois états de stock : non suivi, suivi, rupture (01 §3).
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.sellingPrice,
    this.trackStock = false,
    this.stockQuantity,
    this.stockState = 'untracked',
    this.lowStockThreshold,
    this.categoryId,
    this.categoryName,
    this.sku,
    this.description,
    this.photoUrl,
    this.purchasePrice,
  });

  factory Product.fromJson(Map<String, dynamic> j) {
    final category = j['category'] as Map?;
    return Product(
      id: j['id'] as String,
      name: j['name'] as String,
      sellingPrice: (j['selling_price'] as num).toInt(),
      trackStock: j['track_stock'] == true,
      stockQuantity: (j['stock_quantity'] as num?)?.toInt(),
      stockState: (j['stock_state'] as String?) ?? 'untracked',
      lowStockThreshold: (j['low_stock_threshold'] as num?)?.toInt(),
      categoryId: category == null ? null : '${category['id']}',
      categoryName: category?['name'] as String?,
      sku: j['sku'] as String?,
      description: j['description'] as String?,
      photoUrl: j['photo_url'] as String?,
      purchasePrice: (j['purchase_price'] as num?)?.toInt(),
    );
  }

  final String id;
  final String name;
  final int sellingPrice;
  final bool trackStock;
  final int? stockQuantity;

  /// untracked | out | low | ok (calculé par le serveur)
  final String stockState;
  final int? lowStockThreshold;
  final String? categoryId;
  final String? categoryName;
  final String? sku;
  final String? description;
  final String? photoUrl;
  final int? purchasePrice;

  bool get isOut => stockState == 'out';
  bool get isLow => stockState == 'low';

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'selling_price': sellingPrice,
    'track_stock': trackStock,
    'stock_quantity': stockQuantity,
    'stock_state': stockState,
    'low_stock_threshold': lowStockThreshold,
    'category': categoryId == null
        ? null
        : {'id': int.tryParse(categoryId!) ?? categoryId, 'name': categoryName},
    'sku': sku,
    'description': description,
    'photo_url': photoUrl,
    'purchase_price': ?purchasePrice,
  };
}

/// Ligne sous le nom : "Stock : 50", "Stock non suivi", "Rupture", "Stock faible : 2".
String stockText(Product p) => switch (p.stockState) {
  'untracked' => S.current.stockUntracked,
  'out' => S.current.outOfStock,
  'low' => S.current.lowStock(p.stockQuantity),
  _ => S.current.stockQty(p.stockQuantity),
};
