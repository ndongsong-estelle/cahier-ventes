import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/features/sales/ui/checkout_screen.dart';
import 'package:sellam_now/features/sales/ui/new_sale_screen.dart';
import 'package:sellam_now/features/sales/ui/sale_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';
import '../products/products_test.dart' show productJson;

Map<String, dynamic> saleJson({String status = 'PARTIALLY_PAID', int remaining = 3000}) => {
  'id': 's1',
  'number': 'R-000125',
  'status': status,
  'gross': 7500,
  'discount': 500,
  'net': 7000,
  'paid': 7000 - remaining,
  'remaining': remaining,
  'customer': {'id': 'c1', 'name': 'Marie Mboko', 'phone': '+237690123456'},
  'items': [
    {'product_id': 'p1', 'name': 'Riz parfumé', 'unit_price': 2500, 'quantity': 3, 'total': 7500},
  ],
  'payments': [
    {'id': 'pay1', 'amount': 7000 - remaining, 'method': 'cash', 'kind': 'payment', 'paid_at': '2026-12-01T10:00:00Z'},
  ],
  'sold_at': '2026-12-01T10:00:00Z',
  'cancelled': status == 'CANCELLED' ? {'reason': 'Erreur'} : null,
};

Future<TestEnv> openSale(WidgetTester tester, {String role = 'OWNER'}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server
    ..on('GET /sales/s1', (_) => (200, {'sale': saleJson()}))
    ..on('GET /invoices/s1/pdf', (_) => (200, '%PDF-1.4 reçu'.codeUnits));
  await env.pump(tester);
  GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/ventes/s1');
  await settle(tester);
  return env;
}

void main() {
  testWidgets('détail : lignes, remise, total, payé, reste ; reçu partagé', (tester) async {
    final env = await openSale(tester);
    expect(find.text('R-000125'), findsOneWidget);
    expect(find.text('Riz parfumé'), findsOneWidget);
    expect(find.text('3 × ${formatFcfa(2500)}'), findsOneWidget);
    expect(find.text('- ${formatFcfa(500)}'), findsOneWidget);
    expect(find.text(formatFcfa(7000)), findsOneWidget);
    expect(find.text(formatFcfa(3000)), findsOneWidget);
    expect(find.text('Client : Marie Mboko · +237690123456'), findsOneWidget);

    await tapText(tester, shareReceiptLabel);
    expect(env.server.count('GET /invoices/s1/pdf'), 1);
    expect(env.sharer.pdfs.single.$1, 'recu-R-000125');
  });

  testWidgets('annuler : motif obligatoire', (tester) async {
    final env = await openSale(tester);
    env.server.on('POST /sales/s1/cancel', (_) => (200, {'sale': saleJson(status: 'CANCELLED', remaining: 0)}));
    await tapText(tester, cancelSaleLabel);
    await tester.tap(find.widgetWithText(FilledButton, 'Annuler la vente'));
    await settle(tester);
    expect(find.text('Indiquez le motif.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Motif'), 'Erreur de saisie');
    await tester.tap(find.widgetWithText(FilledButton, 'Annuler la vente'));
    await settle(tester);
    expect(env.server.lastBody('POST /sales/s1/cancel'), {'reason': 'Erreur de saisie'});
  });

  testWidgets('vendeur : pas d annulation', (tester) async {
    await openSale(tester, role: 'SELLER');
    expect(find.text(cancelSaleLabel), findsNothing);
    expect(find.text(salePaymentLabel), findsOneWidget);
  });

  testWidgets('après encaissement : partager le reçu', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    env.server
      ..on('GET /products?search=riz', (_) => (200, {'products': [productJson(id: 'riz', name: 'Riz parfumé', price: 2500)]}))
      ..on('POST /sales', (r) => (201, {'sale': {'id': 's1', 'number': 'R-000125'}, 'change': 0}))
      ..on('GET /invoices/s1/pdf', (_) => (200, '%PDF'.codeUnits));
    await env.pump(tester);
    await tester.tap(find.byTooltip('Nouvelle vente'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('sale-search')), 'riz');
    await settle(tester);
    await tester.tap(find.text('Riz parfumé'));
    await settle(tester);
    await tapText(tester, checkoutLabel);
    await tapText(tester, confirmLabel);
    await tapText(tester, 'Partager le reçu');
    expect(env.sharer.pdfs.single.$1, 'recu-R-000125');
  });
}
