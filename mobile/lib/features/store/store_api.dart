import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_api.dart';
import '../../core/providers.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_store.dart';

class Member {
  const Member({
    required this.id,
    required this.phone,
    this.name,
    required this.role,
  });

  factory Member.fromJson(Map<String, dynamic> j) => Member(
    id: '${j['id']}',
    phone: j['phone'] as String,
    name: j['name'] as String?,
    role: j['role'] as String,
  );

  final String id;
  final String phone;
  final String? name;
  final String role;
}

class Invitation {
  const Invitation({
    required this.id,
    required this.phone,
    required this.role,
    required this.storeName,
  });

  factory Invitation.fromJson(Map<String, dynamic> j) => Invitation(
    id: '${j['id']}',
    phone: j['phone'] as String,
    role: j['role'] as String,
    storeName: ((j['store'] as Map?)?['name'] as String?) ?? '',
  );

  final String id;
  final String phone;
  final String role;
  final String storeName;
}

class Team {
  const Team({
    required this.members,
    required this.invitations,
    required this.maxMembers,
  });

  final List<Member> members;
  final List<Invitation> invitations;
  final int maxMembers;

  bool get full => members.length + invitations.length >= maxMembers;
}

/// Libellé d'un rôle pour l'interface.
String roleLabel(String role) => switch (role) {
  'OWNER' => S.current.roleOwner,
  'MANAGER' => S.current.roleManager,
  _ => S.current.roleSeller,
};

/// /stores/current, collaborateurs et invitations (01 §5, §6).
class StoreApi {
  StoreApi(this.api);
  final ApiClient api;

  Future<StoreInfo> current() async => _store(await api.get('/stores/current'));

  Future<StoreInfo> update({
    required String name,
    String? phone,
    String? address,
    String? city,
  }) async => _store(
    await api.put('/stores/current', {
      'name': name,
      'phone': phone,
      'address': address,
      'city': city,
    }),
  );

  Future<StoreInfo> uploadLogo(String path) async => _store(
    await api.upload('/stores/current/logo', field: 'logo', filePath: path),
  );

  Future<Team> team() async {
    final r = await api.get('/stores/current/members');
    return Team(
      members: [
        for (final m in (r['members'] as List? ?? const []))
          Member.fromJson(m as Map<String, dynamic>),
      ],
      invitations: [
        for (final i in (r['invitations'] as List? ?? const []))
          Invitation.fromJson(i as Map<String, dynamic>),
      ],
      maxMembers: (r['max_members'] as num?)?.toInt() ?? 3,
    );
  }

  Future<void> invite(String phone, String role) =>
      api.post('/stores/current/invitations', {'phone': phone, 'role': role});

  Future<void> cancelInvitation(String id) =>
      api.delete('/stores/current/invitations/$id');

  Future<void> changeRole(String userId, String role) =>
      api.put('/stores/current/members/$userId', {'role': role});

  Future<void> remove(String userId) =>
      api.delete('/stores/current/members/$userId');

  Future<List<Invitation>> myInvitations() async {
    final r = await api.get('/invitations');
    return [
      for (final i in (r['invitations'] as List? ?? const []))
        Invitation.fromJson(i as Map<String, dynamic>),
    ];
  }

  Future<MeInfo> accept(String id) async =>
      MeInfo.fromJson(await api.post('/invitations/$id/accept'));

  Future<void> decline(String id) => api.post('/invitations/$id/decline');

  StoreInfo _store(Map<String, dynamic> r) =>
      StoreInfo.fromJson(r['store'] as Map<String, dynamic>);
}

final storeApiProvider = Provider<StoreApi>(
  (ref) => StoreApi(ref.watch(apiClientProvider)),
);

final currentStoreProvider = FutureProvider.autoDispose<StoreInfo>(
  (ref) => ref.watch(storeApiProvider).current(),
);

final teamProvider = FutureProvider.autoDispose<Team>(
  (ref) => ref.watch(storeApiProvider).team(),
);

final myInvitationsProvider = FutureProvider.autoDispose<List<Invitation>>(
  (ref) => ref.watch(storeApiProvider).myInvitations(),
);
