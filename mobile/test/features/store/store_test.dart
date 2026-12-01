import 'package:sellam_now/core/auth/session.dart';
import 'package:sellam_now/features/store/ui/members_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers.dart';

Future<TestEnv> openMore(
  WidgetTester tester, {
  String role = 'OWNER',
  int invitations = 0,
}) async {
  final env = TestEnv();
  await env.loggedIn(role: role);
  env.server.on('GET /me', (_) => (200, meJson(role: role, invitations: invitations)));
  await env.pump(tester);
  await tester.tap(find.text('Plus'));
  await settle(tester);
  return env;
}

Map<String, dynamic> storeReply({String name = 'Chez Awa', String role = 'OWNER'}) => {
  'store': storeJson(name: name),
  'role': role,
  'permissions': permissionsFor(role),
};

void main() {
  testWidgets('menus selon le rôle', (tester) async {
    await openMore(tester);
    expect(find.text('Mon magasin'), findsOneWidget);
    expect(find.text('Collaborateurs'), findsOneWidget);
    expect(find.text('Propriétaire'), findsOneWidget);
  });

  for (final role in ['MANAGER', 'SELLER']) {
    testWidgets('$role : pas de collaborateurs ni de modification du magasin', (tester) async {
      final env = await openMore(tester, role: role);
      expect(find.text('Collaborateurs'), findsNothing);
      env.server.on('GET /stores/current', (_) => (200, storeReply(role: role)));
      await tapText(tester, 'Mon magasin');
      expect(find.text('Seul le propriétaire peut modifier le magasin.'), findsOneWidget);
      expect(find.text('Enregistrer'), findsNothing);
    });
  }

  testWidgets('modifier le magasin : nom, téléphone, ville', (tester) async {
    final env = await openMore(tester);
    env.server
      ..on('GET /stores/current', (_) => (200, storeReply()))
      ..on('PUT /stores/current', (r) => (200, storeReply(name: (r.data as Map)['name'] as String)));
    await tapText(tester, 'Mon magasin');

    final name = find.widgetWithText(TextField, 'Nom du magasin');
    await tester.enterText(name, 'Boutique Awa');
    await tester.enterText(find.widgetWithText(TextField, 'Téléphone'), '677889900');
    await tapText(tester, 'Enregistrer');

    final body = env.server.lastBody('PUT /stores/current');
    expect(body['name'], 'Boutique Awa');
    expect(body['phone'], '+237677889900');
    expect(body['city'], 'Yaoundé');
    expect(find.text('Magasin enregistré.'), findsOneWidget);
    expect(env.container.read(sessionProvider).shopName, 'Boutique Awa');
  });

  testWidgets('collaborateurs : inviter un gérant', (tester) async {
    final env = await openMore(tester);
    var invited = false;
    env.server
      ..on('GET /stores/current/members', (_) => (200, {
        'members': [
          {'id': 1, 'phone': '+237690123456', 'name': 'Awa', 'role': 'OWNER'},
        ],
        'invitations': [
          if (invited)
            {'id': 7, 'phone': '+237699000001', 'role': 'MANAGER', 'expires_at': '2030-01-01T00:00:00Z', 'store': {'id': 1, 'name': 'Chez Awa'}},
        ],
        'max_members': 3,
      }))
      ..on('POST /stores/current/invitations', (_) {
        invited = true;
        return (201, {'invitation': {}});
      });
    await tapText(tester, 'Collaborateurs');
    expect(find.text('Awa'), findsOneWidget);

    await tapText(tester, inviteButton);
    await tester.enterText(find.widgetWithText(TextField, 'Numéro'), '699000001');
    await tester.tap(find.text('Gérant'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Inviter'));
    await settle(tester);

    expect(env.server.lastBody('POST /stores/current/invitations'), {
      'phone': '+237699000001',
      'role': 'MANAGER',
    });
    expect(find.text('+237699000001'), findsOneWidget);
    expect(find.text('Gérant · en attente'), findsOneWidget);
  });

  testWidgets('collaborateurs : changer le rôle d un vendeur', (tester) async {
    final env = await openMore(tester);
    env.server
      ..on('GET /stores/current/members', (_) => (200, {
        'members': [
          {'id': 1, 'phone': '+237690123456', 'name': 'Awa', 'role': 'OWNER'},
          {'id': 2, 'phone': '+237699000002', 'name': 'Paul', 'role': 'SELLER'},
        ],
        'invitations': [],
        'max_members': 3,
      }))
      ..on('PUT /stores/current/members/2', (_) => (200, {}));
    await tapText(tester, 'Collaborateurs');
    await tester.tap(find.text('Paul'));
    await settle(tester);
    await tester.tap(find.text('Gérant'));
    await settle(tester);
    expect(env.server.lastBody('PUT /stores/current/members/2'), {'role': 'MANAGER'});
  });

  testWidgets('invitation reçue : accepter change le magasin et le rôle', (tester) async {
    final env = await openMore(tester, invitations: 1);
    env.server
      ..on('GET /invitations', (_) => (200, {
        'invitations': [
          {'id': 3, 'phone': '+237690123456', 'role': 'SELLER', 'expires_at': '2030-01-01T00:00:00Z', 'store': {'id': 9, 'name': 'Chez Paul'}},
        ],
      }))
      ..on('POST /invitations/3/accept', (_) => (200, meJson(role: 'SELLER', shop: 'Chez Paul')));
    expect(find.text('Une invitation vous attend'), findsOneWidget);
    await tapText(tester, 'Invitations');
    expect(find.text('Chez Paul vous invite comme vendeur.'), findsOneWidget);
    await tapText(tester, 'Accepter');

    final s = env.container.read(sessionProvider);
    expect(s.role, 'SELLER');
    expect(s.shopName, 'Chez Paul');
    expect(s.can('members.manage'), isFalse);
  });
}
