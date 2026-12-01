import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/features/customers/ui/common.dart';
import 'package:sellam_now/features/customers/ui/customer_screen.dart';
import 'package:sellam_now/features/customers/ui/customers_screen.dart';
import 'package:sellam_now/features/customers/ui/debts_list_screen.dart';
import 'package:sellam_now/features/sales/sale_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Map<String, dynamic> customerJson({String id = 'c1', String name = 'Marie Mboko', String? phone = '+237690123456', int balance = 12000}) =>
    {'id': id, 'name': name, 'phone': phone, 'balance': balance};

Future<TestEnv> openClients(WidgetTester tester, {String role = 'OWNER'}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server
    ..on('GET /customers', (_) => (200, {
      'customers': [
        customerJson(),
        customerJson(id: 'c2', name: 'Paul Nguimatsia', phone: '+237677987654', balance: 0),
      ],
    }))
    ..on('GET /customers/c1', (_) => (200, {
      'customer': {...customerJson(), 'since': DateTime.now().subtract(const Duration(days: 5)).toUtc().toIso8601String(), 'total_bought': 20000, 'total_paid': 8000},
      'sales': [
        {'id': 's1', 'number': 'R-000012', 'status': 'PARTIALLY_PAID', 'net': 20000, 'remaining': 12000, 'sold_at': '2026-11-26T10:00:00Z'},
      ],
      'payments': [
        {'id': 'p1', 'amount': 8000, 'method': 'orange_money', 'kind': 'payment', 'paid_at': '2026-11-26T10:00:00Z'},
      ],
    }));
  await env.pump(tester);
  await tester.tap(find.text('Clients'));
  await settle(tester);
  return env;
}

void main() {
  test('depuis combien de temps', () {
    final now = DateTime(2026, 12, 1, 12);
    expect(sinceText(DateTime(2026, 11, 26, 12), now: now), 'Depuis 5 jours');
    expect(sinceText(DateTime(2026, 11, 24, 12), now: now), 'Depuis 1 semaine');
    expect(sinceText(DateTime(2026, 12, 1, 8), now: now), "Depuis aujourd'hui");
  });

  testWidgets('liste : solde de chaque client', (tester) async {
    await openClients(tester);
    expect(find.text('Marie Mboko'), findsOneWidget);
    expect(find.text('Doit : ${formatFcfa(12000)}'), findsOneWidget);
    expect(find.text('Aucun dû'), findsOneWidget);
  });

  testWidgets('ajouter un client', (tester) async {
    final env = await openClients(tester);
    env.server.on('POST /customers', (r) => (201, {'customer': {...(r.data as Map), 'balance': 0}}));
    await tapText(tester, addCustomerLabel);
    await tester.enterText(find.widgetWithText(TextField, 'Nom du client *'), 'Jeanne Djou');
    await tester.enterText(find.widgetWithText(TextField, 'Téléphone'), '677 00 11 22');
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await settle(tester);
    final body = env.server.lastBody('POST /customers');
    expect(body['name'], 'Jeanne Djou');
    expect(body['phone'], '+237677001122');
    expect(body['id'], matches(RegExp(r'^[0-9a-f-]{36}$')));
  });

  testWidgets('fiche : solde, historique, paiement de la dette', (tester) async {
    final env = await openClients(tester);
    env.server.on('POST /customers/c1/payments', (_) => (201, {'payments': [], 'balance': 7000}));
    await tester.tap(find.text('Marie Mboko'));
    await settle(tester);
    expect(find.text('Depuis 5 jours'), findsOneWidget);
    expect(find.text('R-000012 · ${formatFcfa(20000)}'), findsOneWidget);
    expect(find.textContaining('Orange Money'), findsOneWidget);

    await tapText(tester, payDebtLabel);
    await tester.enterText(find.byKey(const Key('debt-amount')), '15000');
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await settle(tester);
    expect(find.text('Marie Mboko ne doit que ${formatFcfa(12000)}.'), findsOneWidget);
    expect(env.server.count('POST /customers/c1/payments'), 0);

    await tester.enterText(find.byKey(const Key('debt-amount')), '5000');
    await tester.tap(find.text('MTN Mobile Money'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await settle(tester);
    final body = env.server.lastBody('POST /customers/c1/payments');
    expect(body['amount'], 5000);
    expect(body['method'], 'mtn_momo');
    expect(find.text('Paiement enregistré.'), findsOneWidget);
    expect(env.container.read(saleQueueProvider), isEmpty);
  });

  testWidgets('paiement sans réseau : gardé dans la file', (tester) async {
    final env = await openClients(tester);
    await tester.tap(find.text('Marie Mboko'));
    await settle(tester);
    await tapText(tester, payDebtLabel);
    env.server.offline = true;
    await tester.tap(find.widgetWithText(FilledButton, 'Enregistrer'));
    await settle(tester);
    await settle(tester);
    final op = env.container.read(saleQueueProvider).single;
    expect(op.kind, 'payment');
    expect(op.body['amount'], 12000);
    expect(find.textContaining('le paiement sera envoyé'), findsOneWidget);
  });

  testWidgets('rappel WhatsApp prérempli et appel', (tester) async {
    final env = await openClients(tester);
    await tester.tap(find.text('Marie Mboko'));
    await settle(tester);
    await tapText(tester, remindLabel);
    expect(env.opened.last.host, 'wa.me');
    expect(env.opened.last.path, '/237690123456');
    expect(env.opened.last.queryParameters['text'], contains(formatFcfa(12000)));
    expect(env.opened.last.queryParameters['text'], contains('Chez Awa'));
    await tapText(tester, callLabel);
    expect(env.opened.last.scheme, 'tel');
  });

  testWidgets('dettes : filtres, total dû, rappel', (tester) async {
    final env = await openClients(tester);
    env.server
      ..on('GET /debts?filter=open', (_) => (200, {
        'total_due': 20500,
        'customers': [
          {...customerJson(), 'since': '2026-11-26T10:00:00Z'},
          {...customerJson(id: 'c3', name: 'Jeanne Djou', phone: null, balance: 8500), 'since': '2026-11-24T10:00:00Z'},
        ],
      }))
      ..on('GET /debts?filter=settled', (_) => (200, {
        'total_due': 20500,
        'customers': [customerJson(id: 'c2', name: 'Paul Nguimatsia', balance: 0)],
      }));
    await tapText(tester, debtsEntry);
    expect(tester.widget<Text>(find.byKey(const Key('total-due'))).data, formatFcfa(20500));
    expect(find.text('Jeanne Djou'), findsOneWidget);

    await tapText(tester, sendReminderLabel);
    // Seuls les clients avec un numéro sont proposés.
    expect(find.text('Jeanne Djou'), findsOneWidget);
    await tester.tap(find.text('Marie Mboko').last);
    await settle(tester);
    expect(env.opened.last.host, 'wa.me');

    await tester.tap(find.text('Régularisées'));
    await settle(tester);
    expect(env.server.count('GET /debts?filter=settled'), 1);
    expect(find.text('Paul Nguimatsia'), findsOneWidget);
  });

  testWidgets('vendeur : pas de modification de la fiche', (tester) async {
    await openClients(tester, role: 'SELLER');
    await tester.tap(find.text('Marie Mboko'));
    await settle(tester);
    expect(find.byTooltip('Modifier'), findsNothing);
    expect(find.text(payDebtLabel), findsOneWidget);
  });
}
