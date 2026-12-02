import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sellam_now/core/router/router.dart';
import 'package:sellam_now/features/account/ui/phone_screen.dart';
import 'package:sellam_now/features/more/more_screen.dart';

import 'helpers.dart';

void main() {
  testWidgets("Connectée : l'app démarre sur l'Accueil, barre des maquettes", (
    tester,
  ) async {
    final env = TestEnv();
    await env.loggedIn();
    await env.pump(tester);
    expect(find.text('Accueil'), findsWidgets);
    expect(find.byTooltip('Nouvelle vente'), findsOneWidget);
    expect(find.text('Clients'), findsOneWidget);
    expect(find.text('Articles'), findsOneWidget);

    await tester.tap(find.text('Articles'));
    await settle(tester);
    expect(find.text('Mes articles'), findsOneWidget);
    await tester.tap(find.text('Accueil').last);
    await settle(tester);

    await tester.tap(find.text('Plus'));
    await settle(tester);
    expect(find.text(helpLabel), findsOneWidget);
    await scrollTo(tester, deleteAccountLabel); // la ligne « Langue » allonge la liste
    expect(find.text(deleteAccountLabel), findsOneWidget);
  });

  testWidgets('aucun écran de la v4 n est accessible', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    await env.pump(tester);
    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    for (final path in ['/vendre', '/bilan', '/reglages', '/on-me-doit', '/personne/1', '/article/nouveau', '/vente/1/recu']) {
      router.go(path);
      await settle(tester);
      expect(find.text(notFoundText), findsOneWidget, reason: path);
    }
  });

  testWidgets('Plus : suppression du compte avec le code secret', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    env.server
      ..on('GET /me', (_) => (200, meJson()))
      ..on('DELETE /me', (r) => (r.data as Map)['pin'] == '4826' ? (200, {'deleted': true}) : (422, {'code': 'wrong_pin', 'message': 'x'}));
    await env.pump(tester);
    await settle(tester);
    await tester.tap(find.text('Plus'));
    await settle(tester);
    await tapText(tester, deleteAccountLabel);
    await tester.enterText(find.widgetWithText(TextField, 'Votre code secret'), '4826');
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await settle(tester);
    expect(env.server.lastBody('DELETE /me'), {'pin': '4826'});
    expect(find.text(welcomeText), findsOneWidget);
  });

  testWidgets('Pas connectée : écran du numéro', (tester) async {
    final env = TestEnv();
    await env.pump(tester);
    expect(find.text(welcomeText), findsOneWidget);
  });
}
