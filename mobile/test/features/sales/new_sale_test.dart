import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/features/sales/sale_queue.dart';
import 'package:sellam_now/features/sales/ui/checkout_screen.dart';
import 'package:sellam_now/features/sales/ui/new_sale_screen.dart';
import 'package:sellam_now/features/sales/ui/pending_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';
import '../products/products_test.dart' show productJson;

Map<String, dynamic> saleReply(Map body, {String number = 'R-000001', int change = 0}) => {
  'sale': {'id': body['id'], 'number': number, 'status': 'PAID'},
  'change': change,
};

Future<TestEnv> openNewSale(WidgetTester tester, {String role = 'OWNER'}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server
    ..on('GET /products?search=riz', (_) => (200, {
      'products': [productJson(id: 'riz', name: 'Riz parfumé', price: 2500, quantity: 50)],
    }))
    ..on('GET /products?search=savon', (_) => (200, {'products': []}))
    ..on('GET /products?search=sac', (_) => (200, {
      'products': [productJson(id: 'sac', name: 'Sac', price: 3333)],
    }))
    ..on('GET /products?search=lait', (_) => (200, {
      'products': [productJson(id: 'lait', name: 'Lait', price: 4000, quantity: 1)],
    }))
    ..on('GET /customers', (_) => (200, {'customers': []}));
  await env.pump(tester);
  await tester.tap(find.byTooltip('Nouvelle vente'));
  await settle(tester);
  return env;
}

Future<void> addByName(WidgetTester tester, String query, String name) async {
  await tester.enterText(find.byKey(const Key('sale-search')), query);
  await settle(tester);
  await tester.tap(find.text(name));
  await settle(tester);
}

void main() {
  testWidgets('panier : ajout, +/−, total, encaissement payé', (tester) async {
    final env = await openNewSale(tester);
    env.server.on('POST /sales', (r) => (201, saleReply(r.data as Map)));

    await addByName(tester, 'riz', 'Riz parfumé');
    expect(find.byKey(const Key('qty-riz')), findsOneWidget);
    await tester.tap(find.byTooltip('Plus'));
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('qty-riz'))).data, '2');
    expect(tester.widget<Text>(find.byKey(const Key('total'))).data, formatFcfa(5000));

    await tapText(tester, checkoutLabel);
    await tapText(tester, confirmLabel);
    final body = env.server.lastBody('POST /sales');
    expect(body['items'], [
      {'product_id': 'riz', 'quantity': 2, 'name': 'Riz parfumé', 'unit_price': 2500},
    ]);
    expect((body['payment'] as Map)['amount'], 5000);
    expect((body['payment'] as Map)['method'], 'cash');
    expect(body.containsKey('customer'), isFalse);
    expect(find.text('Vente enregistrée'), findsOneWidget);
    expect(find.text('Reçu R-000001'), findsOneWidget);

    await tapText(tester, 'Nouvelle vente');
    expect(find.byKey(const Key('qty-riz')), findsNothing);
  });

  testWidgets('article créé depuis la vente et ajouté au panier existant', (tester) async {
    final env = await openNewSale(tester);
    env.server.on('POST /products', (r) => (201, {'product': {}}));
    await addByName(tester, 'riz', 'Riz parfumé');

    await tester.enterText(find.byKey(const Key('sale-search')), 'savon');
    await settle(tester);
    expect(find.text('Aucun article ne correspond.'), findsOneWidget);
    await tapText(tester, createProductLabel);
    expect(find.text('savon'), findsWidgets); // nom prérempli
    await tester.enterText(find.widgetWithText(TextField, 'Prix de vente *'), '500');
    await tapText(tester, 'Ajouter au panier');

    final body = env.server.lastBody('POST /products');
    expect(body['name'], 'savon');
    expect(body['selling_price'], 500);
    expect(body['stock_quantity'], isNull);
    expect(find.byKey(const Key('qty-riz')), findsOneWidget);
    expect(find.byKey(Key('qty-${body['id']}')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('total'))).data, formatFcfa(3000));
  });

  testWidgets('fermer la fenêtre sans enregistrer : panier intact', (tester) async {
    final env = await openNewSale(tester);
    await addByName(tester, 'riz', 'Riz parfumé');
    await tapText(tester, 'Créer un article');
    expect(find.text('Nouvel article'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // en dehors de la fenêtre
    await settle(tester);
    expect(find.text('Nouvel article'), findsNothing);
    expect(find.byKey(const Key('qty-riz')), findsOneWidget);
    expect(env.server.count('POST /products'), 0);
  });

  testWidgets('remise en % : arrondie comme le serveur et envoyée', (tester) async {
    final env = await openNewSale(tester);
    env.server.on('POST /sales', (r) => (201, saleReply(r.data as Map)));
    await addByName(tester, 'sac', 'Sac');
    await tester.tap(find.byKey(const Key('discount')));
    await settle(tester);
    await tester.tap(find.text('%'));
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextField, 'Valeur de la remise'), '10');
    await tapText(tester, 'Appliquer');
    expect(tester.widget<Text>(find.byKey(const Key('discount'))).data, '- ${formatFcfa(333)}');
    expect(tester.widget<Text>(find.byKey(const Key('total'))).data, formatFcfa(3000));

    await tapText(tester, checkoutLabel);
    await tapText(tester, confirmLabel);
    final body = env.server.lastBody('POST /sales');
    expect(body['discount'], {'type': 'percent', 'value': 10});
    expect((body['payment'] as Map)['amount'], 3000);
  });

  testWidgets('crédit sans client refusé, puis client créé avec la vente', (tester) async {
    final env = await openNewSale(tester);
    env.server.on('POST /sales', (r) => (201, saleReply(r.data as Map)));
    await addByName(tester, 'riz', 'Riz parfumé');
    await tapText(tester, checkoutLabel);
    await tester.enterText(find.byKey(const Key('received')), '1000');
    await tapText(tester, confirmLabel);
    expect(find.text('Choisissez le client : il reste ${formatFcfa(1500)} à payer.'), findsOneWidget);
    expect(env.server.count('POST /sales'), 0);

    await tapText(tester, chooseCustomerLabel);
    await tapText(tester, 'Nouveau client');
    await tester.enterText(find.widgetWithText(TextField, 'Nom du client *'), 'Marie Mboko');
    await tester.enterText(find.widgetWithText(TextField, 'Téléphone'), '690123456');
    await tapText(tester, 'Ajouter ce client');
    expect(find.text('Marie Mboko'), findsOneWidget);
    await tapText(tester, confirmLabel);

    final body = env.server.lastBody('POST /sales');
    expect((body['customer'] as Map)['name'], 'Marie Mboko');
    expect((body['customer'] as Map)['phone'], '+237690123456');
    expect((body['payment'] as Map)['amount'], 1000);
  });

  testWidgets('hors ligne : vente gardée, puis envoyée une seule fois', (tester) async {
    final env = await openNewSale(tester);
    var posts = 0;
    env.server.on('POST /sales', (r) {
      posts++;
      return (201, saleReply(r.data as Map));
    });
    await addByName(tester, 'riz', 'Riz parfumé');
    await tapText(tester, checkoutLabel);
    env.server.offline = true;
    await tapText(tester, confirmLabel);
    expect(find.text('Vente gardée'), findsOneWidget);
    expect(find.text(queuedText), findsOneWidget);
    await tapText(tester, 'Nouvelle vente');

    expect(find.text(pendingBanner(1, 0)), findsOneWidget);
    final saved = env.container.read(saleQueueProvider).single;
    expect(saved.kind, 'sale');

    env.server.offline = false;
    await tapText(tester, pendingBanner(1, 0));
    await tapText(tester, retryLabel);
    expect(posts, 1);
    expect(env.server.lastBody('POST /sales')['id'], saved.id);
    expect(find.text('Tout est envoyé.'), findsOneWidget);
    expect(env.container.read(saleQueueProvider), isEmpty);

    // Revenir sur l'écran relance la file : rien n'est renvoyé.
    await tester.pageBack();
    await settle(tester);
    expect(posts, 1);
  });

  testWidgets('refus du serveur (stock) : message, panier gardé', (tester) async {
    final env = await openNewSale(tester);
    env.server.on('POST /sales', (_) => (422, {
      'code': 'stock_insufficient',
      'message': 'Il ne reste que 1 « Riz parfumé ».',
    }));
    await addByName(tester, 'riz', 'Riz parfumé');
    await tapText(tester, checkoutLabel);
    await tapText(tester, confirmLabel);
    expect(find.text('Il ne reste que 1 « Riz parfumé ».'), findsOneWidget);
    expect(env.container.read(saleQueueProvider), isEmpty);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('qty-riz')), findsOneWidget);
  });

  testWidgets('stock suivi : pas plus que le disponible', (tester) async {
    await openNewSale(tester);
    await addByName(tester, 'lait', 'Lait');
    await tester.tap(find.byTooltip('Plus'));
    await settle(tester);
    expect(find.text('Il ne reste que 1 « Lait ».'), findsOneWidget);
    expect(find.text('Corriger le stock'), findsOneWidget);
  });
}
