import 'strings.dart';

/// Textes : products.
extension SProducts on S {
  String lowStockLine(String state, int? qty) => t(
    state == 'out' ? 'Rupture' : 'Stock faible : $qty',
    state == 'out' ? 'Out of stock' : 'Low stock: $qty',
  );
  String get stockUntracked => t('Stock non suivi', 'Stock not tracked');
  String get outOfStock => t('Rupture', 'Out of stock');
  String lowStock(int? qty) => t('Stock faible : $qty', 'Low stock: $qty');
  String stockQty(int? qty) => t('Stock : $qty', 'Stock: $qty');
  String get moreDetails =>
      t('Plus de détails sur l\'article', 'More product details');
  String get stockHelp => t(
    'Laissez vide si vous ne souhaitez pas suivre le stock',
    'Leave empty if you do not want to track stock',
  );
  String get setStockZero => t('Définir le stock à zéro', 'Set stock to zero');
  String get adjustStock => t('Ajuster le stock', 'Adjust stock');
  String get product => t('Article', 'Product');
  String get nameRequired =>
      t('Écrivez le nom de l\'article.', 'Enter the product name.');
  String get priceRequired => t(
    'Le prix de vente doit être plus grand que 0.',
    'The selling price must be greater than 0.',
  );
  String get quantityWhole => t(
    'La quantité est un nombre entier.',
    'The quantity must be a whole number.',
  );
  String get productSaved => t('Article enregistré.', 'Product saved.');
  String get newProduct => t('Nouvel article', 'New product');
  String get addPhoto => t('Ajouter une photo', 'Add a photo');
  String get productName => t('Nom de l\'article *', 'Product name *');
  String get sellingPrice => t('Prix de vente *', 'Selling price *');
  String get stockQuantity => t('Quantité en stock', 'Quantity in stock');
  String get addStock => t('Ajouter du stock', 'Add stock');
  String get trackStock => t('Suivre le stock', 'Track stock');
  String get stockNoLongerTracked =>
      t('Stock plus suivi', 'Stock no longer tracked');
  String get category => t('Catégorie', 'Category');
  String get costPrice => t('Prix d\'achat', 'Cost price');
  String get sku => t('Référence', 'SKU / reference');
  String get description => t('Description', 'Description');
  String get lowStockThreshold => t('Seuil d\'alerte', 'Low-stock alert level');
  String get lowStockHelp => t(
    'Prévenez-moi quand il en reste autant',
    'Alert me when only this many are left',
  );
  String get addThisProduct => t('Ajouter cet article', 'Add this product');
  String get readOnlyProduct => t(
    'Votre rôle permet de consulter cet article, pas de le modifier.',
    'Your role lets you view this product, not edit it.',
  );
  String get untrackStock =>
      t('Ne plus suivre le stock', 'Stop tracking stock');
  String get enterQuantity => t('Indiquez une quantité.', 'Enter a quantity.');
  String get enterReason => t('Indiquez le motif.', 'Enter the reason.');
  String get newQuantity => t('Nouvelle quantité', 'New quantity');
  String get reason => t('Motif', 'Reason');
  String get changePhoto => t('Changer la photo', 'Change the photo');
  String get quantity => t('Quantité', 'Quantity');
  String get offlineProducts => t(
    'Pas de réseau : voici vos derniers articles connus.',
    'No network: here are your last known products.',
  );
  String get myProducts => t('Mes articles', 'My products');
  String get searchProduct =>
      t('Rechercher un article…', 'Search for a product…');
  String get emptyProducts => t(
    'Ajoutez vos articles avec un prix (et une photo si vous voulez) : ils seront prêts pour vos ventes.',
    'Add your products with a price (and a photo if you like): they will be ready for your sales.',
  );
  String newProductOp(String name) =>
      t('Nouvel article : $name', 'New product: $name');
  String photoOp(String name) => t('Photo : $name', 'Photo: $name');
  String get photoAdded => t('Photo ajoutée', 'Photo added');
}
