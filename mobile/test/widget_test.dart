import 'package:flutter_test/flutter_test.dart';
import 'package:sellam_now/features/account/ui/phone_screen.dart';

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
    await tapText(tester, 'Réglages');
    expect(find.text('Réglages'), findsOneWidget);
  });

  testWidgets('Pas connectée : écran du numéro', (tester) async {
    final env = TestEnv();
    await env.pump(tester);
    expect(find.text(welcomeText), findsOneWidget);
  });
}
