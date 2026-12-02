import 'package:sellam_now/core/db/database.dart';
import 'package:sellam_now/core/db/settings_store.dart';
import 'package:sellam_now/core/router/router.dart' show Routes;
import 'package:sellam_now/core/telemetry/error_reporter.dart';
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

ErrorReporter reporter({
  required List<Map<String, dynamic>> sent,
  bool Function()? offline,
  DateTime Function()? clock,
}) {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  return ErrorReporter(
    settings: SettingsStore(db),
    clock: clock,
    send: (body) async {
      if (offline?.call() ?? false) throw Exception('offline');
      sent.add(body);
    },
    context: () async => {
      'app_version': '2.1.0',
      'locale': 'en',
      'device_id': null,
    },
  );
}

void main() {
  test('rapport : message, pile, écran, derniers écrans, contexte ; jamais de clé vide', () async {
    final sent = <Map<String, dynamic>>[];
    final r = reporter(sent: sent)
      ..setScreen('/home')
      ..crumb('sale queued')
      ..setScreen('/sales/:id')
      ..setScreen('/sales/:id'); // même écran : pas de doublon
    await r.record(
      'flutter',
      StateError('boom'),
      StackTrace.current,
      requestId: 'rid-1',
    );

    expect(sent, hasLength(1));
    final body = sent.single;
    expect(body['app_version'], '2.1.0');
    expect(body['locale'], 'en');
    expect(body.containsKey('device_id'), isFalse);
    final e = (body['errors'] as List).single as Map;
    expect(e['kind'], 'flutter');
    expect(e['message'], 'Bad state: boom');
    expect(e['screen'], '/sales/:id');
    expect(e['breadcrumbs'], [
      'screen /home',
      'sale queued',
      'screen /sales/:id',
    ]);
    expect(e['request_id'], 'rid-1');
    expect(e['stack'], contains('error_reporter_test.dart'));
    expect(e['id'], hasLength(36));
  });

  test(
    'sans réseau : gardé sur le téléphone, envoyé au retour, une seule fois',
    () async {
      final sent = <Map<String, dynamic>>[];
      var offline = true;
      final r = reporter(sent: sent, offline: () => offline);
      await r.record('async', Exception('a'), null);
      await r.record('async', Exception('b'), null);
      expect(sent, isEmpty);

      offline = false;
      await r.flush();
      expect(sent, hasLength(1));
      expect(
        (sent.single['errors'] as List).map((e) => (e as Map)['message']),
        ['Exception: a', 'Exception: b'],
      );
      await r.flush();
      expect(sent, hasLength(1));
    },
  );

  test('même erreur répétée à chaque image : une fois par minute', () async {
    final sent = <Map<String, dynamic>>[];
    var now = DateTime(2026, 12, 2, 10);
    final r = reporter(sent: sent, clock: () => now);
    for (var i = 0; i < 30; i++) {
      await r.record('flutter', 'RenderFlex overflowed', null);
    }
    now = now.add(const Duration(seconds: 61));
    await r.record('flutter', 'RenderFlex overflowed', null);
    expect(sent, hasLength(2));
  });

  test('longtemps hors ligne : 50 rapports au plus, les plus récents, envoyés par lots de 20', () async {
    final sent = <Map<String, dynamic>>[];
    var offline = true;
    final r = reporter(sent: sent, offline: () => offline);
    for (var i = 0; i < 60; i++) {
      await r.record('async', 'erreur $i', null);
    }
    offline = false;
    await r.flush();
    final all = sent
        .expand((b) => b['errors'] as List)
        .map((e) => (e as Map)['message'])
        .toList();
    expect(sent.map((b) => (b['errors'] as List).length), [20, 20, 10]);
    expect(all.first, 'erreur 10');
    expect(all.last, 'erreur 59');
  });

  test('textes longs tronqués, 15 derniers écrans au plus', () async {
    final sent = <Map<String, dynamic>>[];
    final r = reporter(sent: sent);
    for (var i = 0; i < 20; i++) {
      r.crumb('étape $i');
    }
    await r.record('async', 'x' * 2000, null);
    final e = (sent.single['errors'] as List).single as Map;
    expect((e['message'] as String).length, 500);
    expect((e['breadcrumbs'] as List).length, 15);
    expect((e['breadcrumbs'] as List).first, 'étape 5');
  });

  testWidgets(
    'réponse 5xx de l’API : rapport « api » avec l’identifiant de requête, en-têtes envoyés',
    (tester) async {
      final env = TestEnv();
      await env.loggedIn();
      env.server
        ..on(
          'GET /dashboard?period=today',
          (_) => (500, {'message': 'Server Error'}),
        )
        ..on('POST /client-errors', (_) => (202, {'received': 1}));
      await env.pump(tester);
      await settle(tester);

      expect(env.server.count('POST /client-errors'), 1);
      final dash = env.server.calls.firstWhere(
        (c) => c.path.startsWith('/dashboard'),
      );
      expect(dash.headers['X-App-Version'], isNotEmpty);
      expect(dash.headers['X-App-Locale'], anyOf('fr', 'en'));
      final rid = dash.headers['X-Request-Id'] as String;
      final e =
          (env.server.lastBody('POST /client-errors')['errors'] as List).single
              as Map;
      expect(e['kind'], 'api');
      expect(e['request_id'], rid);
      expect(e['message'], contains('GET /dashboard'));
      expect(e['screen'], Routes.today);
    },
  );

  testWidgets(
    'l’envoi d’un rapport qui échoue en 5xx ne crée pas de nouveau rapport',
    (tester) async {
      final env = TestEnv();
      await env.loggedIn();
      env.server
        ..on(
          'GET /dashboard?period=today',
          (_) => (500, {'message': 'Server Error'}),
        )
        ..on('POST /client-errors', (_) => (500, {'message': 'Server Error'}));
      await env.pump(tester);
      expect(env.server.count('POST /client-errors'), 1);
    },
  );
}
