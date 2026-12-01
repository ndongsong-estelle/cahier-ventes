import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/features/home/home_screen.dart';
import 'package:sellam_now/features/home/subscription_banner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Map<String, dynamic> dashJson({String period = 'today', bool mine = false}) => {
  'period': period,
  'sales_net': 125000,
  'sales_count': 12,
  'collected': 98500,
  'trend_percent': 12,
  'series': [0, 20000, 50000, 125000],
  'latest_sales': [
    {'id': 's1', 'number': 'R-000125', 'net': 6500, 'status': 'PARTIALLY_PAID', 'customer': 'Marie Mboko', 'sold_at': '2026-12-01T10:00:00Z'},
  ],
  'scope': mine ? 'mine' : 'store',
  if (!mine) 'gross_profit': 31000,
  if (!mine) 'margin_coverage_percent': 80,
  if (!mine) ...{
    'debts_remaining': 20500,
    'customers_with_debt': 3,
    'customers_count': 10,
    'products_count': 245,
    'low_stock': [
      {'id': 'p9', 'name': 'Sucre', 'stock_quantity': 0, 'stock_state': 'out'},
    ],
  },
};

Future<TestEnv> openHome(WidgetTester tester, {String role = 'OWNER'}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server
    ..on('GET /dashboard?period=today', (_) => (200, dashJson(mine: role == 'SELLER')))
    ..on('GET /dashboard?period=week', (_) => (200, {...dashJson(period: 'week'), 'sales_net': 640000}));
  await env.pump(tester);
  return env;
}

void main() {
  testWidgets('Accueil : chiffres, tendance, dettes, articles, dernières ventes, alertes', (tester) async {
    await openHome(tester);
    expect(tester.widget<Text>(find.byKey(const Key('sales-net'))).data, formatFcfa(125000));
    expect(tester.widget<Text>(find.byKey(const Key('trend'))).data, '↑ +12 %');
    expect(tester.widget<Text>(find.byKey(const Key('sales-count'))).data, '12');
    expect(tester.widget<Text>(find.byKey(const Key('collected'))).data, formatFcfa(98500));
    expect(tester.widget<Text>(find.byKey(const Key('debtors'))).data, '3');
    expect(find.text(formatFcfa(20500)), findsOneWidget);
    expect(find.text('245'), findsOneWidget);
    await scrollTo(tester, 'R-000125 · Marie Mboko');
    expect(find.text('R-000125 · Marie Mboko'), findsOneWidget);
    await scrollTo(tester, 'Sucre');
    expect(find.text('Rupture'), findsOneWidget);
  });

  testWidgets('propriétaire : bénéfice brut estimé et part couverte', (tester) async {
    await openHome(tester);
    await scrollTo(tester, 'calculé sur 80 % de vos ventes');
    expect(tester.widget<Text>(find.byKey(const Key('profit'))).data, 'Bénéfice brut estimé : ${formatFcfa(31000)}');
  });

  testWidgets('abonnement expiré : bandeau et bouton WhatsApp', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    env.server
      ..on('GET /dashboard?period=today', (_) => (200, dashJson()))
      ..on('GET /me', (_) {
        final me = meJson();
        (me['store'] as Map)['subscription'] = {'status': 'expired', 'sales_blocked': true};
        return (200, me);
      });
    await env.pump(tester);
    await settle(tester);
    expect(find.text(expiredTitle), findsOneWidget);
    await tapText(tester, 'Contacter Ladons');
    expect(env.opened.last.host, 'wa.me');
  });

  testWidgets('filtre de période : la semaine', (tester) async {
    final env = await openHome(tester);
    await tester.tap(find.text('Semaine'));
    await settle(tester);
    expect(env.server.count('GET /dashboard?period=week'), 1);
    expect(tester.widget<Text>(find.byKey(const Key('sales-net'))).data, formatFcfa(640000));
  });

  testWidgets('vendeur : ses ventes du jour, sans filtres ni dettes', (tester) async {
    await openHome(tester, role: 'SELLER');
    expect(find.text('Vos ventes du jour'), findsOneWidget);
    expect(find.text('Semaine'), findsNothing);
    expect(find.byKey(const Key('debtors')), findsNothing);
    expect(find.text(addProductAction), findsOneWidget);
  });

  testWidgets('actions rapides : nouvelle vente', (tester) async {
    await openHome(tester);
    await tapText(tester, newSaleAction);
    expect(find.text('Nouvelle vente'), findsWidgets);
    expect(find.byKey(const Key('sale-search')), findsOneWidget);
  });

  testWidgets('une dernière vente ouvre son détail', (tester) async {
    final env = await openHome(tester);
    env.server.on('GET /sales/s1', (_) => (200, {
      'sale': {
        'id': 's1', 'number': 'R-000125', 'status': 'PAID', 'gross': 6500, 'discount': 0, 'net': 6500,
        'paid': 6500, 'remaining': 0, 'items': [], 'payments': [], 'sold_at': '2026-12-01T10:00:00Z',
      },
    }));
    await tapText(tester, 'R-000125 · Marie Mboko');
    expect(env.server.count('GET /sales/s1'), 1);
  });
}
