import 'package:sellam_now/features/sales/ui/checkout_screen.dart';
import 'package:sellam_now/features/sales/ui/new_sale_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';
import '../products/products_test.dart' show productJson;
import '../sales/new_sale_test.dart' show addByName, saleReply;

Map<String, dynamic> gate(String status, {int count = 0}) => {
  'status': status,
  'sales_count': count,
  'remind_after': 30,
  'block_after': 50,
};

/// Commerçant connecté dont le serveur renvoie cet état de vérification.
Future<TestEnv> openWith(
  WidgetTester tester,
  Map<String, dynamic> check, {
  String role = 'OWNER',
}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server
    ..on(
      'GET /me',
      (_) => (
        200,
        {
          ...meJson(role: role),
          'store': {...storeJson(), 'phone_check': check},
        },
      ),
    )
    ..on(
      'GET /auth/config',
      (_) => (200, {'mode': 'none', 'support_whatsapp': '+237699000000'}),
    )
    ..on(
      'GET /products?search=riz',
      (_) => (
        200,
        {
          'products': [
            productJson(id: 'riz', name: 'Riz parfumé', price: 2500),
          ],
        },
      ),
    );
  await env.pump(tester);
  await settle(tester);
  return env;
}

void main() {
  testWidgets(
    'relance à partir de 30 ventes : bandeau, ventes restantes, message WhatsApp prêt vers l’aide',
    (tester) async {
      final env = await openWith(tester, gate('remind', count: 32));
      expect(find.byKey(const Key('verify-banner')), findsOneWidget);
      expect(find.textContaining('Encore 18 ventes'), findsOneWidget);

      await tapText(tester, 'Vérifier sur WhatsApp');
      final uri = env.opened.single;
      expect(uri.host, 'wa.me');
      expect(uri.path, '/237699000000');
      expect(
        uri.queryParameters['text'],
        'Valider mon compte Sellam Now – Chez Awa – +237690123456',
      );
      expect(find.textContaining('Ladons valide votre numéro'), findsOneWidget);
    },
  );

  testWidgets(
    'sous le seuil ou numéro vérifié : aucun bandeau ; Plus propose la vérification tant qu’elle n’est pas faite',
    (tester) async {
      await openWith(tester, gate('ok', count: 3));
      expect(find.byKey(const Key('verify-banner')), findsNothing);
      await tester.tap(find.text('Plus'));
      await settle(tester);
      expect(find.text('Vérifier mon numéro'), findsOneWidget);
    },
  );

  testWidgets('numéro vérifié : rien à faire, pas de ligne dans Plus', (
    tester,
  ) async {
    await openWith(tester, gate('verified'));
    expect(find.byKey(const Key('verify-banner')), findsNothing);
    await tester.tap(find.text('Plus'));
    await settle(tester);
    expect(find.text('Vérifier mon numéro'), findsNothing);
  });

  testWidgets(
    '50 ventes : nouvelle vente remplacée par l’invitation à vérifier',
    (tester) async {
      await openWith(tester, gate('blocked', count: 50));
      await tester.tap(find.byTooltip('Nouvelle vente'));
      await settle(tester);
      expect(find.byKey(const Key('verify-blocked')), findsOneWidget);
      expect(find.byKey(const Key('sale-search')), findsNothing);
      expect(find.text('Vérifier sur WhatsApp'), findsOneWidget);
    },
  );

  testWidgets(
    'vendeur d’un magasin en attente : message pour le propriétaire, pas de bouton',
    (tester) async {
      await openWith(tester, gate('blocked', count: 50), role: 'SELLER');
      await tester.tap(find.byTooltip('Nouvelle vente'));
      await settle(tester);
      expect(
        find.textContaining('le propriétaire du magasin doit vérifier'),
        findsOneWidget,
      );
      expect(find.text('Vérifier sur WhatsApp'), findsNothing);
    },
  );

  testWidgets(
    'la 50e vente renvoie « blocked » : la vente suivante attend la vérification',
    (tester) async {
      final env = await openWith(tester, gate('remind', count: 49));
      env.server.on(
        'POST /sales',
        (r) => (
          201,
          {
            ...saleReply(r.data as Map),
            'phone_check': gate('blocked', count: 50),
          },
        ),
      );
      await tester.tap(find.byTooltip('Nouvelle vente'));
      await settle(tester);
      await addByName(tester, 'riz', 'Riz parfumé');
      await tapText(tester, checkoutLabel);
      await tapText(tester, confirmLabel);
      expect(find.text('Vente enregistrée'), findsOneWidget);
      await tapText(tester, 'Nouvelle vente');
      expect(find.byKey(const Key('verify-blocked')), findsOneWidget);
      expect(
        await tester.runAsync(() => env.settingsForTest().get('phone_check')),
        contains('blocked'),
      );
    },
  );

  testWidgets(
    'sans réseau : les ventes gardées sont comptées, la mise en attente arrive quand même',
    (tester) async {
      final env = await openWith(tester, gate('remind', count: 49));
      await tester.tap(find.byTooltip('Nouvelle vente'));
      await settle(tester);
      await addByName(tester, 'riz', 'Riz parfumé');
      env.server.offline = true;
      await tapText(tester, checkoutLabel);
      await tapText(tester, confirmLabel);
      expect(find.text('Vente gardée'), findsOneWidget);
      await tapText(tester, 'Nouvelle vente');
      expect(find.byKey(const Key('verify-blocked')), findsOneWidget);
    },
  );

  testWidgets(
    'vente refusée par le serveur pour numéro non vérifié : message clair',
    (tester) async {
      final env = await openWith(tester, gate('remind', count: 40));
      env.server.on(
        'POST /sales',
        (_) => (403, {'code': 'phone_unverified', 'message': 'x'}),
      );
      await tester.tap(find.byTooltip('Nouvelle vente'));
      await settle(tester);
      await addByName(tester, 'riz', 'Riz parfumé');
      await tapText(tester, checkoutLabel);
      await tapText(tester, confirmLabel);
      expect(
        find.text(
          'Vérifiez le numéro du propriétaire sur WhatsApp pour continuer à vendre.',
        ),
        findsOneWidget,
      );
    },
  );
}
