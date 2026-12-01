import 'dart:convert';
import 'dart:io';

import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/core/photos/photo_service.dart';
import 'package:sellam_now/core/providers.dart';
import 'package:sellam_now/features/products/products_api.dart';
import 'package:sellam_now/features/products/ui/product_form_screen.dart';
import 'package:sellam_now/features/products/ui/products_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

class FakePhotos implements PhotoService {
  String? next;

  @override
  Future<String?> pick({bool camera = false}) async => next;

  @override
  Future<void> delete(String path) async {}
}

const onePixelPng =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==';

Map<String, dynamic> productJson({
  String id = 'p1',
  String name = 'Riz parfumé',
  int price = 2500,
  int? quantity,
  String? state,
  int? threshold,
  String? category,
}) => {
  'id': id,
  'name': name,
  'selling_price': price,
  'track_stock': quantity != null,
  'stock_quantity': quantity,
  'stock_state': state ?? (quantity == null ? 'untracked' : (quantity == 0 ? 'out' : 'ok')),
  'low_stock_threshold': threshold,
  'category': category == null ? null : {'id': 1, 'name': category},
  'sku': null,
  'description': null,
  'photo_url': null,
};

Future<TestEnv> openArticles(
  WidgetTester tester, {
  String role = 'OWNER',
  List<Map<String, dynamic>> products = const [],
  FakePhotos? photos,
  bool offline = false,
}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server.on('GET /products', (_) => (200, {'products': products}));
  await env.pumpWith(tester, [
    photoServiceProvider.overrideWithValue(photos ?? FakePhotos()),
  ]);
  env.server.offline = offline;
  await tester.tap(find.text('Articles'));
  await settle(tester);
  return env;
}

void main() {
  testWidgets('liste : prix et trois états de stock', (tester) async {
    await openArticles(tester, products: [
      productJson(id: 'a', name: 'Riz parfumé'),
      productJson(id: 'b', name: 'Huile palme', price: 3000, quantity: 50),
      productJson(id: 'c', name: 'Sucre', price: 1500, quantity: 0),
      productJson(id: 'd', name: 'Lait', price: 4000, quantity: 2, state: 'low', threshold: 3),
    ]);
    expect(find.text('Riz parfumé'), findsOneWidget);
    expect(find.text(formatFcfa(2500)), findsOneWidget);
    expect(find.text('Stock non suivi'), findsOneWidget);
    expect(find.text('Stock : 50'), findsOneWidget);
    expect(find.text('Rupture'), findsOneWidget);
    expect(find.text('Stock faible : 2'), findsOneWidget);
  });

  testWidgets('recherche : le texte part au serveur', (tester) async {
    final env = await openArticles(tester);
    env.server.on('GET /products?search=riz', (_) => (200, {'products': [productJson()]}));
    await tester.enterText(find.byType(TextField), 'riz');
    await settle(tester);
    expect(env.server.count('GET /products?search=riz'), 1);
    expect(find.text('Riz parfumé'), findsOneWidget);
  });

  testWidgets('sans réseau : derniers articles connus', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    await tester.runAsync(
      () => env.settingsForTest().set(
        ProductsApi.cacheKey,
        jsonEncode([productJson(name: 'Savon')]),
      ),
    );
    env.server.offline = true;
    await env.pump(tester);
    await tester.tap(find.text('Articles'));
    await settle(tester);
    expect(find.text(offlineProducts), findsOneWidget);
    expect(find.text('Savon'), findsOneWidget);
  });

  testWidgets('quantité vide = non suivi (null), 0 = rupture (0)', (tester) async {
    final env = await openArticles(tester);
    env.server.on('POST /products', (r) => (201, {'product': productJson()}));

    await tapText(tester, addProductLabel);
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Riz parfumé');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '2500');
    await tapText(tester, 'Ajouter cet article');
    var body = env.server.lastBody('POST /products');
    expect(body['stock_quantity'], isNull);
    expect(body.containsKey('stock_quantity'), isTrue);
    expect(body['selling_price'], 2500);
    expect(body['id'], matches(RegExp(r'^[0-9a-f-]{36}$')));

    await tapText(tester, addProductLabel);
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Sucre');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '1500');
    await tester.enterText(find.widgetWithText(TextField, 'Quantité en stock'), '0');
    await tapText(tester, 'Ajouter cet article');
    body = env.server.lastBody('POST /products');
    expect(body['stock_quantity'], 0);
  });

  testWidgets('prix obligatoire et > 0', (tester) async {
    final env = await openArticles(tester);
    await tapText(tester, addProductLabel);
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Riz');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '0');
    await tapText(tester, 'Ajouter cet article');
    expect(find.text('Le prix de vente doit être plus grand que 0.'), findsOneWidget);
    expect(env.server.count('POST /products'), 0);
  });

  testWidgets('"Plus de détails" se replie sans rien perdre', (tester) async {
    final env = await openArticles(tester);
    env.server.on('POST /products', (r) => (201, {'product': productJson()}));
    await tapText(tester, addProductLabel);
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Pagne');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '8000');

    await tapText(tester, moreDetailsLabel);
    await tester.enterText(find.widgetWithText(TextField, 'Catégorie'), 'Tissus');
    await tester.enterText(find.widgetWithText(TextField, "Prix d'achat"), '5000');
    await tapText(tester, moreDetailsLabel);
    expect(find.widgetWithText(TextField, 'Catégorie'), findsNothing);
    await tapText(tester, moreDetailsLabel);
    expect(find.text('Tissus'), findsOneWidget);

    await tapText(tester, moreDetailsLabel);
    await tapText(tester, 'Ajouter cet article');
    final body = env.server.lastBody('POST /products');
    expect(body['category_name'], 'Tissus');
    expect(body['purchase_price'], 5000);
  });

  testWidgets('avec photo : envoyée après la création ; sans photo : aucun envoi', (tester) async {
    final photos = FakePhotos();
    final env = await openArticles(tester, photos: photos);
    env.server
      ..on('POST /products', (_) => (201, {'product': productJson()}))
      ..on('POST /products/p1/photo', (_) => (200, {'product': productJson()}));

    await tapText(tester, addProductLabel);
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Riz');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '2500');
    await tapText(tester, 'Ajouter cet article');
    expect(env.server.count('POST /products/p1/photo'), 0);

    final file = await tester.runAsync(() async {
      final dir = await Directory.systemTemp.createTemp('photo');
      return File('${dir.path}/riz.png')..writeAsBytesSync(base64Decode(onePixelPng));
    });
    photos.next = file!.path;
    await tapText(tester, addProductLabel);
    await tapText(tester, 'Ajouter une photo');
    await tester.enterText(find.widgetWithText(TextField, "Nom de l'article *"), 'Riz');
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '2500');
    await tester.runAsync(() async {
      await tester.tap(find.text('Ajouter cet article'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await settle(tester);
    expect(env.server.count('POST /products/p1/photo'), 1);
  });

  testWidgets('article non suivi : "Définir le stock à zéro"', (tester) async {
    final env = await openArticles(tester, products: [productJson()]);
    env.server
      ..on('GET /products/p1', (_) => (200, {'product': productJson()}))
      ..on('POST /stock/movements', (_) => (201, {'product': productJson(quantity: 0)}));
    await tester.tap(find.text('Riz parfumé'));
    await settle(tester);
    expect(find.text('Stock non suivi'), findsOneWidget);

    await tapText(tester, setZeroLabel);
    expect(env.server.lastBody('POST /stock/movements'), {
      'product_id': 'p1',
      'type': 'track',
      'quantity': 0,
      'reason': setZeroLabel,
    });
    expect(find.text('Rupture'), findsOneWidget);
  });

  testWidgets('ajuster le stock : nouvelle quantité et motif', (tester) async {
    final env = await openArticles(tester, products: [productJson(quantity: 10)]);
    env.server
      ..on('GET /products/p1', (_) => (200, {'product': productJson(quantity: 10)}))
      ..on('POST /stock/movements', (_) => (201, {'product': productJson(quantity: 7)}));
    await tester.tap(find.text('Riz parfumé'));
    await settle(tester);

    await tapText(tester, adjustLabel);
    await tester.enterText(find.widgetWithText(TextField, 'Nouvelle quantité'), '7');
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer').last);
    await settle(tester);
    expect(find.text('Indiquez le motif.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Motif'), 'Inventaire');
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer').last);
    await settle(tester);

    expect(env.server.lastBody('POST /stock/movements'), {
      'product_id': 'p1',
      'type': 'adjust',
      'quantity': 7,
      'reason': 'Inventaire',
    });
    expect(find.text('Stock : 7'), findsOneWidget);
  });

  testWidgets('vendeur : consultation seulement, pas de stock ni de prix d achat', (tester) async {
    final env = await openArticles(tester, role: 'SELLER', products: [productJson(quantity: 3)]);
    env.server.on('GET /products/p1', (_) => (200, {'product': productJson(quantity: 3)}));
    // Il peut créer un article (pour une vente), pas modifier.
    expect(find.text(addProductLabel), findsOneWidget);
    await tester.tap(find.text('Riz parfumé'));
    await settle(tester);
    expect(find.text('Votre rôle permet de consulter cet article, pas de le modifier.'), findsOneWidget);
    expect(find.text(adjustLabel), findsNothing);
    await tapText(tester, moreDetailsLabel);
    expect(find.widgetWithText(TextField, "Prix d'achat"), findsNothing);
  });
}

