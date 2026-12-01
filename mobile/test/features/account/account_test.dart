import 'package:sellam_now/core/auth/token_store.dart';
import 'package:sellam_now/core/providers.dart';
import 'package:sellam_now/features/account/account_flow.dart' show serverDownMessage;
import 'package:sellam_now/features/account/ui/phone_screen.dart';
import 'package:sellam_now/features/account/ui/pin_login_screen.dart';
import 'package:sellam_now/features/account/ui/whatsapp_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Future<void> enterPhone(WidgetTester tester) async {
  await tester.enterText(find.byType(TextField), '6 90 12 34 56');
  await tapText(tester, 'Continuer');
}

Future<void> typePin(WidgetTester tester, String pin) async {
  for (final d in pin.split('')) {
    await tester.tap(find.text(d).last);
  }
  await settle(tester);
}

void config(TestEnv env, String mode) =>
    env.server.on('GET /auth/config', (_) => (200, {
      'mode': mode,
      'whatsapp': mode == 'whatsapp' || mode == 'both',
      'sms': mode == 'sms' || mode == 'both',
      'poll_seconds': 2,
      'ttl_seconds': 600,
      'support_whatsapp': '+237699999999',
    }));

void main() {
  group('mode sans vérification (numéro + code secret)', () {
    testWidgets('création du compte', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server
        ..on('POST /auth/check', (_) => (200, {'exists': false, 'has_pin': false}))
        ..on('POST /auth/register', (_) => (201, meJson(token: 'abc')));
      await env.pump(tester);

      expect(find.text(welcomeText), findsOneWidget);
      await enterPhone(tester);
      expect(env.server.lastBody('POST /auth/check')['phone'], '+237690123456');

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '4826');
      await tester.enterText(fields.at(1), '4826');
      await tapText(tester, 'Créer mon compte');

      expect(await env.tokens.read(SecureKey.token), 'abc');
      final body = env.server.lastBody('POST /auth/register');
      expect(body['pin'], '4826');
      expect(body.containsKey('shop_name'), isFalse);
      expect((body['device'] as Map)['id'], isNotEmpty);
      expect(find.text('Plus'), findsOneWidget);
    });

    testWidgets('code faible refusé sans appeler le serveur', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server.on('POST /auth/check', (_) => (200, {'exists': false, 'has_pin': false}));
      await env.pump(tester);
      await enterPhone(tester);

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), '1234');
      await tester.enterText(fields.at(1), '1234');
      await tapText(tester, 'Créer mon compte');
      expect(find.text('Choisissez un code plus difficile à deviner.'), findsOneWidget);
      expect(env.server.count('POST /auth/register'), 0);

      await tester.enterText(fields.at(0), '4826');
      await tester.enterText(fields.at(1), '4862');
      await tapText(tester, 'Créer mon compte');
      expect(find.text('Les deux codes ne sont pas pareils.'), findsOneWidget);
    });

    testWidgets('connexion avec le code secret, puis mauvais code', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server
        ..on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': true}))
        ..on('POST /auth/login', (r) {
          if ((r.data as Map)['pin'] != '4826') {
            return (422, {'code': 'wrong_pin', 'message': 'x'});
          }
          return (200, meJson(token: 'tok2'));
        });
      await env.pump(tester);
      await enterPhone(tester);
      expect(find.text('Bonjour ! Tapez votre code secret'), findsOneWidget);

      await typePin(tester, '1112');
      expect(find.text("Ce n'est pas le bon code secret."), findsOneWidget);
      await typePin(tester, '4826');
      expect(await env.tokens.read(SecureKey.token), 'tok2');
      expect(find.text('Plus'), findsOneWidget);
    });

    testWidgets('trop d essais : message du verrouillage', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server
        ..on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': true}))
        ..on('POST /auth/login', (_) => (423, {
          'code': 'locked',
          'message': "Trop d'essais. Réessayez dans 15 minutes.",
        }));
      await env.pump(tester);
      await enterPhone(tester);
      await typePin(tester, '4826');
      expect(find.text("Trop d'essais. Réessayez dans 15 minutes."), findsOneWidget);
    });

    testWidgets('Code oublié ? ouvre WhatsApp vers l aide', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server.on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': true}));
      await env.pump(tester);
      await enterPhone(tester);
      await tapText(tester, forgotPinText);
      expect(env.opened.single.host, 'wa.me');
      expect(env.opened.single.path, '/237699999999');
      expect(env.opened.single.queryParameters['text'], contains('+237690123456'));
    });

    testWidgets('compte sans code secret : renvoyé vers l aide', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server.on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': false}));
      await env.pump(tester);
      await enterPhone(tester);
      expect(find.text("Contacter l'aide"), findsOneWidget);
      await tapText(tester, "Contacter l'aide");
      expect(env.opened.single.host, 'wa.me');
    });

    testWidgets('sans réseau : message et Réessayer', (tester) async {
      final env = TestEnv();
      config(env, 'none');
      env.server
        ..offline = true
        ..on('POST /auth/check', (_) => (200, {'exists': false, 'has_pin': false}));
      await env.pump(tester);
      await enterPhone(tester);
      expect(
        find.text('Il faut internet pour ouvrir votre compte. Réessayez quand vous avez du réseau.'),
        findsOneWidget,
      );
      env.server.offline = false;
      await tapText(tester, 'Réessayer');
      expect(find.text('Créer mon compte'), findsWidgets);
    });
  });

  group('vérification par WhatsApp', () {
    testWidgets('message prérempli, attente du statut, connexion', (tester) async {
      final env = TestEnv();
      config(env, 'whatsapp');
      var polls = 0;
      env.server
        ..on('POST /auth/whatsapp/init', (_) => (201, {
          'id': 'v1',
          'wa_link': 'https://wa.me/237600000000?text=SELLAM-123456',
          'expires_at': '2030-01-01T00:00:00Z',
        }))
        ..on('GET /auth/whatsapp/status/v1', (_) {
          polls++;
          return polls < 2
              ? (200, {'status': 'pending'})
              : (200, {'status': 'verified', ...meJson(token: 'wa-token')});
        });
      await env.pump(tester);
      await enterPhone(tester);

      expect(find.text(whatsappButton), findsOneWidget);
      expect(find.text(smsFallback), findsNothing);
      expect(env.server.count('POST /auth/check'), 0);
      await tapText(tester, whatsappButton);
      expect(env.opened.single.toString(), contains('SELLAM-123456'));

      for (var i = 0; i < 3 && polls < 2; i++) {
        await tester.pump(const Duration(seconds: 2));
        await settle(tester);
      }
      expect(await env.tokens.read(SecureKey.token), 'wa-token');
      expect(find.text('Plus'), findsOneWidget);
    });

    testWidgets('délai dépassé : Recommencer relance une demande', (tester) async {
      final env = TestEnv();
      config(env, 'whatsapp');
      env.server
        ..on('POST /auth/whatsapp/init', (_) => (201, {
          'id': 'v1',
          'wa_link': 'https://wa.me/237600000000?text=SELLAM-123456',
        }))
        ..on('GET /auth/whatsapp/status/v1', (_) => (200, {'status': 'expired'}));
      await env.pump(tester);
      await enterPhone(tester);
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(find.text(expiredText), findsOneWidget);

      await tapText(tester, 'Recommencer');
      expect(env.server.count('POST /auth/whatsapp/init'), 2);
    });

    testWidgets('les deux canaux : lien de repli vers le SMS', (tester) async {
      final env = TestEnv();
      config(env, 'both');
      env.server
        ..on('POST /auth/whatsapp/init', (_) => (201, {
          'id': 'v1',
          'wa_link': 'https://wa.me/237600000000?text=SELLAM-123456',
        }))
        ..on('GET /auth/whatsapp/status/v1', (_) => (200, {'status': 'pending'}))
        ..on('POST /auth/sms/send', (_) => (201, {'id': 's1'}));
      await env.pump(tester);
      await enterPhone(tester);
      await tapText(tester, smsFallback);
      expect(find.text('Code reçu par SMS'), findsOneWidget);
      expect(env.server.count('POST /auth/sms/send'), 1);
    });
  });

  group('vérification par SMS', () {
    testWidgets('code envoyé, mauvais code, bon code', (tester) async {
      final env = TestEnv();
      config(env, 'sms');
      env.server
        ..on('POST /auth/sms/send', (_) => (201, {'id': 's1'}))
        ..on('POST /auth/sms/verify', (r) => (r.data as Map)['code'] == '654321'
            ? (200, {'status': 'verified', ...meJson(token: 'sms-token')})
            : (422, {'code': 'wrong_code', 'message': 'x'}));
      await env.pump(tester);
      await enterPhone(tester);
      expect(env.server.lastBody('POST /auth/sms/send')['phone'], '+237690123456');

      await tester.enterText(find.byKey(const Key('sms-code')), '111111');
      await settle(tester);
      expect(find.text('Ce code ne marche pas. Vérifiez le SMS.'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('sms-code')), '654321');
      await settle(tester);
      expect(env.server.lastBody('POST /auth/sms/verify'), {'id': 's1', 'code': '654321'});
      expect(await env.tokens.read(SecureKey.token), 'sms-token');
    });

    testWidgets('code expiré : renvoi possible tout de suite', (tester) async {
      final env = TestEnv();
      config(env, 'sms');
      env.server
        ..on('POST /auth/sms/send', (_) => (201, {'id': 's1'}))
        ..on('POST /auth/sms/verify', (_) => (410, {'code': 'expired', 'message': 'x'}));
      await env.pump(tester);
      await enterPhone(tester);
      await tester.enterText(find.byKey(const Key('sms-code')), '111111');
      await settle(tester);
      expect(find.text('Ce code a expiré. Demandez-en un nouveau.'), findsOneWidget);
      await tapText(tester, 'Renvoyer le code');
      expect(env.server.count('POST /auth/sms/send'), 2);
    });
  });

  testWidgets('passage en mode sans vérification : code secret demandé une fois', (tester) async {
    final env = TestEnv();
    config(env, 'sms');
    env.server
      ..on('POST /auth/sms/send', (_) => (201, {'id': 's1'}))
      ..on('POST /auth/sms/verify', (_) => (200, {'status': 'verified', ...meJson(token: 't', needsPin: true)}))
      ..on('POST /auth/pin', (_) => (200, meJson()));
    await env.pump(tester);
    await enterPhone(tester);
    await tester.enterText(find.byKey(const Key('sms-code')), '654321');
    await settle(tester);

    expect(find.text('Choisissez un nouveau code secret'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '4826');
    await tester.enterText(fields.at(1), '4826');
    await tapText(tester, 'Continuer');
    expect(env.server.lastBody('POST /auth/pin'), {'new_pin': '4826'});
    expect(find.text('Plus'), findsOneWidget);
  });

  testWidgets('code provisoire : nouveau code demandé après connexion', (tester) async {
    final env = TestEnv();
    config(env, 'none');
    env.server
      ..on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': true}))
      ..on('POST /auth/login', (_) => (200, meJson(token: 't', mustChangePin: true)))
      ..on('POST /auth/pin', (_) => (200, meJson()));
    await env.pump(tester);
    await enterPhone(tester);
    await typePin(tester, '5073');
    expect(find.text('Choisissez un nouveau code secret'), findsOneWidget);

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '4826');
    await tester.enterText(fields.at(1), '4826');
    await tapText(tester, 'Continuer');
    expect(env.server.lastBody('POST /auth/pin'), {'current_pin': '5073', 'new_pin': '4826'});
    expect(find.text('Plus'), findsOneWidget);
  });

  testWidgets('401 : token effacé, retour au numéro avec le message', (tester) async {
    final env = TestEnv();
    await env.loggedIn();
    env.server.on('GET /me', (_) => (401, {'message': 'Unauthenticated.'}));
    await env.pump(tester);
    await settle(tester);

    expect(find.text('Votre compte est ouvert sur un autre téléphone.'), findsOneWidget);
    expect(find.text(welcomeText), findsOneWidget);
    expect(await env.tokens.read(SecureKey.token), isNull);
  });

  testWidgets('données d un autre compte effacées à la connexion', (tester) async {
    final env = TestEnv();
    await env.loggedIn(userId: '9');
    await env.tokens.write(SecureKey.token, null);
    config(env, 'none');
    env.server
      ..on('POST /auth/check', (_) => (200, {'exists': true, 'has_pin': true}))
      ..on('POST /auth/login', (_) => (200, meJson(token: 't', id: 5)));
    await env.pump(tester);
    final store = env.container.read(settingsStoreProvider);
    await tester.runAsync(() => store.set('pending_ops', '[]'));
    await tester.runAsync(() => store.set('cache_products', '[{"id":"x"}]'));
    final deviceBefore = await tester.runAsync(
      () => env.container.read(settingsStoreProvider).get('device_id'),
    );

    await enterPhone(tester);
    await typePin(tester, '4826');

    expect(await tester.runAsync(() => store.get('cache_products')), isNull);
    final settings = env.container.read(settingsStoreProvider);
    expect(await tester.runAsync(() => settings.get('user_id')), '5');
    expect(await tester.runAsync(() => settings.get('role')), 'OWNER');
    expect(await tester.runAsync(() => settings.get('device_id')), deviceBefore);
  });

  testWidgets('panne du serveur : message simple, jamais de SQL', (tester) async {
    final env = TestEnv();
    env.server.on('GET /auth/config', (_) => (500, {
      'message': 'SQLSTATE[HY000]: General error: 1 no such table: settings',
    }));
    await env.pump(tester);
    await enterPhone(tester);
    expect(find.text(serverDownMessage), findsOneWidget);
    expect(find.textContaining('SQLSTATE'), findsNothing);
  });
}
