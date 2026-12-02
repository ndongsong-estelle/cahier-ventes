import 'dart:io';

import 'package:sellam_now/core/format/dates.dart';
import 'package:sellam_now/core/format/fcfa.dart';
import 'package:sellam_now/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Key, Size, Text;

import '../features/customers/customers_test.dart' show customerJson;
import '../features/home/home_test.dart' show dashJson;
import '../features/products/products_test.dart' show productJson;
import '../helpers.dart';

Future<void> chooseLanguage(WidgetTester tester, String code) async {
  await tester.tap(find.byKey(const Key('language-menu')));
  await settle(tester);
  await tester.tap(find.byKey(Key('language-$code')).last);
  await settle(tester);
}

void main() {
  tearDown(() => S.current = S.fr);

  testWidgets(
    'premier écran : menu de langue, passage en anglais, choix gardé au redémarrage',
    (tester) async {
      final env = TestEnv();
      await env.pump(tester);
      expect(find.text('Votre numéro'), findsOneWidget);
      expect(find.text('FR'), findsOneWidget);

      await chooseLanguage(tester, 'en');
      expect(find.text('Your number'), findsOneWidget);
      expect(find.text('Continue'), findsOneWidget);
      expect(find.text('Your sales, hassle-free.'), findsOneWidget);
      expect(find.text('EN'), findsOneWidget);
      expect(
        await tester.runAsync(() => env.settingsForTest().get('locale')),
        'en',
      );

      // Nouveau lancement : l'anglais est relu sur le téléphone.
      final again = TestEnv()..deviceLanguage = 'fr';
      await again.settingsForTest().set('locale', 'en');
      await again.pump(tester);
      expect(find.text('Your number'), findsOneWidget);
    },
  );

  testWidgets('téléphone en anglais, sans choix : l’app démarre en anglais', (
    tester,
  ) async {
    final env = TestEnv()..deviceLanguage = 'en';
    await env.pump(tester);
    expect(find.text('Your number'), findsOneWidget);
  });

  testWidgets('téléphone dans une autre langue : français', (tester) async {
    final env = TestEnv()..deviceLanguage = 'de';
    await env.pump(tester);
    expect(find.text('Votre numéro'), findsOneWidget);
  });

  testWidgets(
    'Plus > Langue : onglets, accueil et montants en anglais, langue envoyée au serveur',
    (tester) async {
      final env = TestEnv();
      await env.loggedIn();
      env.server
        ..on('GET /dashboard?period=today', (_) => (200, dashJson()))
        ..on(
          'GET /dashboard?period=week',
          (_) => (200, dashJson(period: 'week')),
        );
      await env.pump(tester);
      await tester.tap(find.text('Plus'));
      await settle(tester);
      await scrollTo(tester, 'Langue');
      await chooseLanguage(tester, 'en');

      expect(find.text('Language'), findsOneWidget);
      for (final tab in ['Home', 'Products', 'Customers', 'More']) {
        expect(find.text(tab), findsWidgets, reason: tab);
      }
      await tester.tap(find.text('Home'));
      await settle(tester);
      expect(find.text('Collected'), findsOneWidget);
      expect(find.text('Customers on credit'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('sales-net'))).data,
        '125,000${nbsp}FCFA',
      );
      // Requête suivante : la langue choisie part avec (messages du serveur, reçus).
      await tester.tap(find.text('Week'));
      await settle(tester);
      final last = env.server.calls.lastWhere(
        (c) => c.path.startsWith('/dashboard'),
      );
      expect(last.path, contains('week'));
      expect(last.headers['X-App-Locale'], 'en');
    },
  );

  testWidgets(
    'anglais sur petit téléphone (360 × 740, police agrandie) : écrans principaux sans débordement',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final env = TestEnv()..deviceLanguage = 'en';
      await env.loggedIn();
      env.server
        ..on('GET /dashboard?period=today', (_) => (200, dashJson()))
        ..on(
          'GET /products',
          (_) => (
            200,
            {
              'products': [
                productJson(),
                productJson(id: 'p2', name: 'Palm oil', quantity: 0),
              ],
            },
          ),
        )
        ..on(
          'GET /customers',
          (_) => (
            200,
            {
              'customers': [customerJson()],
            },
          ),
        );
      await env.pump(tester);
      expect(tester.takeException(), isNull);
      for (final tab in ['Products', 'Customers', 'More', 'Home']) {
        await tester.tap(find.text(tab).last);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: tab);
      }
      await tester.tap(find.byTooltip('New sale'));
      await settle(tester);
      expect(find.text('New sale'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  test('formats : dates et montants selon la langue', () {
    final d = DateTime(2026, 12, 2, 10);
    S.current = S.fr;
    expect(formatDay(d), 'Mercredi 2 décembre');
    expect(formatFcfa(15000), '15${nbsp}000${nbsp}FCFA');
    S.current = S.en;
    expect(formatDay(d), 'Wednesday 2 December');
    expect(formatDate(d), '2 December 2026');
    expect(formatFcfa(1500000), '1,500,000${nbsp}FCFA');
    expect(formatFcfa(-500), '-500${nbsp}FCFA');
  });

  test('chaque texte a une version anglaise différente du français (sauf mots identiques)', () {
    // Mots qui s'écrivent pareil dans les deux langues.
    const same = {
      'Total',
      'Description',
      'Invitations',
      'Orange Money',
      'Version \$v',
      'Photo : \$name',
    };
    final pairs = RegExp(
      r"t\(\s*('(?:[^'\\]|\\.)*'|"
      '"'
      r'(?:[^"\\]|\\.)*"'
      r"),\s*('(?:[^'\\]|\\.)*'|"
      '"'
      r'(?:[^"\\]|\\.)*"'
      r")\s*,?\s*\)",
    );
    var count = 0;
    for (final f in Directory(
      'lib/l10n',
    ).listSync().whereType<File>().where((f) => f.path.contains('/s_'))) {
      for (final m in pairs.allMatches(f.readAsStringSync())) {
        final fr = m.group(1)!.substring(1, m.group(1)!.length - 1);
        final en = m.group(2)!.substring(1, m.group(2)!.length - 1);
        count++;
        expect(fr.trim(), isNotEmpty, reason: '${f.path}: $en');
        expect(en.trim(), isNotEmpty, reason: '${f.path}: $fr');
        if (!same.contains(fr)) {
          expect(en, isNot(fr), reason: '${f.path}: « $fr » non traduit');
        }
        expect(
          en,
          isNot(matches(RegExp(r'[éèàùâêîôûç«»]'))),
          reason: '${f.path}: accent dans « $en »',
        );
      }
    }
    expect(count, greaterThan(200));
  });

  test('aucun texte français en dur hors des fichiers de traduction', () {
    final accented = RegExp(
      r"'[^'\n]*[éèàùâêîôûçÉ«»][^'\n]*'|"
      '"'
      r'[^"\n]*[éèàùâêîôûçÉ«»][^"\n]*"',
    );
    final offenders = <String>[];
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      final p = f.path;
      if (!p.endsWith('.dart') ||
          p.contains('/l10n/') ||
          p.endsWith('.g.dart') ||
          p.endsWith('dates.dart')) {
        continue;
      }
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        final l = lines[i].trim();
        if (l.startsWith('//')) continue;
        if (accented.hasMatch(l)) offenders.add('$p:${i + 1}: $l');
      }
    }
    expect(offenders, isEmpty);
  });
}
