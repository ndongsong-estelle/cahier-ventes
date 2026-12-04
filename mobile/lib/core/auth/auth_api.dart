import '../api/api_client.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_common.dart';

/// Canaux de vérification annoncés par GET /auth/config.
class AuthConfig {
  const AuthConfig({
    required this.mode,
    this.pollSeconds = 2,
    this.ttlSeconds = 600,
    this.supportWhatsapp,
  });

  factory AuthConfig.fromJson(Map<String, dynamic> j) => AuthConfig(
    mode: (j['mode'] as String?) ?? 'none',
    pollSeconds: (j['poll_seconds'] as num?)?.toInt() ?? 2,
    ttlSeconds: (j['ttl_seconds'] as num?)?.toInt() ?? 600,
    supportWhatsapp: j['support_whatsapp'] as String?,
  );

  /// whatsapp | sms | both | none
  final String mode;
  final int pollSeconds;
  final int ttlSeconds;
  final String? supportWhatsapp;

  bool get whatsapp => mode == 'whatsapp' || mode == 'both';
  bool get sms => mode == 'sms' || mode == 'both';

  /// Aucun canal : numéro + code secret.
  bool get unverified => mode == 'none';
}

class AccountUser {
  const AccountUser({
    required this.id,
    required this.phone,
    this.name,
    this.phoneVerified = false,
    this.hasPin = false,
  });

  factory AccountUser.fromJson(Map<String, dynamic> j) => AccountUser(
    id: '${j['id']}',
    phone: j['phone'] as String,
    name: j['name'] as String?,
    phoneVerified: j['phone_verified'] == true,
    hasPin: j['has_pin'] == true,
  );

  final String id;
  final String phone;
  final String? name;
  final bool phoneVerified;
  final bool hasPin;
}

/// Vérification différée du numéro du propriétaire (mode sans vérification) :
/// verified | ok | remind (bandeau) | blocked (nouvelles ventes en attente de vérification).
class VerificationGate {
  const VerificationGate({
    this.status = 'verified',
    this.salesCount,
    this.remindAfter = 30,
    this.blockAfter = 50,
  });

  /// Absent (ancien serveur) : considéré comme vérifié, pour ne jamais bloquer à tort.
  factory VerificationGate.fromJson(Object? json) {
    if (json is! Map) return const VerificationGate();
    return VerificationGate(
      status: (json['status'] as String?) ?? 'verified',
      salesCount: (json['sales_count'] as num?)?.toInt(),
      remindAfter: (json['remind_after'] as num?)?.toInt() ?? 30,
      blockAfter: (json['block_after'] as num?)?.toInt() ?? 50,
    );
  }

  final String status;
  final int? salesCount;
  final int remindAfter;
  final int blockAfter;

  bool get verified => status == 'verified';
  bool get remind => status == 'remind';
  bool get blocked => status == 'blocked';

  /// Ventes encore possibles avant la mise en attente.
  int get salesLeft => (blockAfter - (salesCount ?? 0)).clamp(0, blockAfter);

  /// Vente gardée hors ligne : on compte localement pour bloquer à temps, même sans réseau.
  VerificationGate afterOfflineSale() {
    if (verified) return this;
    final n = (salesCount ?? 0) + 1;
    return VerificationGate(
      status: n >= blockAfter ? 'blocked' : (n >= remindAfter ? 'remind' : 'ok'),
      salesCount: n,
      remindAfter: remindAfter,
      blockAfter: blockAfter,
    );
  }

  Map<String, Object?> toJson() => {
    'status': status,
    'sales_count': salesCount,
    'remind_after': remindAfter,
    'block_after': blockAfter,
  };
}

class StoreInfo {
  const StoreInfo({
    required this.id,
    required this.name,
    this.phone,
    this.address,
    this.city,
    this.logoUrl,
    this.plan = 'essai',
    this.planExpiresAt,
    this.maxMembers = 3,
    this.subscription = 'trial',
    this.salesBlocked = false,
    this.phoneCheck = const VerificationGate(),
  });

  factory StoreInfo.fromJson(Map<String, dynamic> j) => StoreInfo(
    phoneCheck: VerificationGate.fromJson(j['phone_check']),
    subscription: ((j['subscription'] as Map?)?['status'] as String?) ?? 'trial',
    salesBlocked: (j['subscription'] as Map?)?['sales_blocked'] == true,
    id: '${j['id']}',
    name: (j['name'] as String?) ?? S.current.myShop,
    phone: j['phone'] as String?,
    address: j['address'] as String?,
    city: j['city'] as String?,
    logoUrl: j['logo_url'] as String?,
    plan: (j['plan'] as String?) ?? 'essai',
    planExpiresAt: DateTime.tryParse('${j['plan_expires_at']}'),
    maxMembers: (j['max_members'] as num?)?.toInt() ?? 3,
  );

  final String id;
  final String name;
  final String? phone;
  final String? address;
  final String? city;
  final String? logoUrl;
  final String plan;
  final DateTime? planExpiresAt;
  final int maxMembers;

  /// trial | active | expired
  final String subscription;
  final bool salesBlocked;
  final VerificationGate phoneCheck;
}

/// Réponse de /me et de chaque connexion.
class MeInfo {
  const MeInfo({
    required this.user,
    this.store,
    this.role,
    this.permissions = const [],
    this.pendingInvitations = 0,
    this.mustChangePin = false,
    this.needsPin = false,
  });

  factory MeInfo.fromJson(Map<String, dynamic> j) => MeInfo(
    user: AccountUser.fromJson(j['user'] as Map<String, dynamic>),
    store: j['store'] is Map<String, dynamic>
        ? StoreInfo.fromJson(j['store'] as Map<String, dynamic>)
        : null,
    role: j['role'] as String?,
    permissions: [
      for (final p in (j['permissions'] as List?) ?? const []) '$p',
    ],
    pendingInvitations: (j['pending_invitations'] as num?)?.toInt() ?? 0,
    mustChangePin: j['must_change_pin'] == true,
    needsPin: j['needs_pin'] == true,
  );

  final AccountUser user;
  final StoreInfo? store;
  final String? role;
  final List<String> permissions;
  final int pendingInvitations;
  final bool mustChangePin;
  final bool needsPin;
}

class AuthResult {
  const AuthResult({required this.token, required this.me});

  final String token;
  final MeInfo me;

  AccountUser get user => me.user;
  bool get mustChangePin => me.mustChangePin;
}

class PhoneCheck {
  const PhoneCheck({required this.exists, required this.hasPin});
  final bool exists;
  final bool hasPin;
}

class WhatsAppStart {
  const WhatsAppStart({required this.id, required this.link});
  final String id;
  final Uri link;
}

/// pending | verified | expired | used (+ session quand verified).
class VerificationStatus {
  const VerificationStatus(this.status, [this.result]);
  final String status;
  final AuthResult? result;
}

/// Appels /auth et /me.
class AuthApi {
  AuthApi(this.api);
  final ApiClient api;

  Future<AuthConfig> config() async =>
      AuthConfig.fromJson(await api.get('/auth/config'));

  Future<PhoneCheck> check(String phone) async {
    final r = await api.post('/auth/check', {'phone': phone});
    return PhoneCheck(exists: r['exists'] == true, hasPin: r['has_pin'] == true);
  }

  Future<WhatsAppStart> whatsappInit(
    String phone,
    Map<String, dynamic> device,
  ) async {
    final r = await api.post('/auth/whatsapp/init', {
      'phone': phone,
      'device': device,
    });
    return WhatsAppStart(
      id: r['id'] as String,
      link: Uri.parse(r['wa_link'] as String),
    );
  }

  Future<VerificationStatus> whatsappStatus(String id) async {
    final r = await api.get('/auth/whatsapp/status/$id');
    final status = (r['status'] as String?) ?? 'pending';
    return VerificationStatus(
      status,
      r['token'] is String ? result(r) : null,
    );
  }

  /// Renvoie l'identifiant de la demande.
  Future<String> smsSend(String phone, Map<String, dynamic> device) async {
    final r = await api.post('/auth/sms/send', {
      'phone': phone,
      'device': device,
    });
    return r['id'] as String;
  }

  Future<AuthResult> smsVerify(String id, String code) async =>
      result(await api.post('/auth/sms/verify', {'id': id, 'code': code}));

  Future<AuthResult> register({
    required String phone,
    required String pin,
    required Map<String, dynamic> device,
  }) async => result(
    await api.post('/auth/register', {
      'phone': phone,
      'pin': pin,
      'device': device,
    }),
  );

  Future<AuthResult> login({
    required String phone,
    required String pin,
    required Map<String, dynamic> device,
  }) async => result(
    await api.post('/auth/login', {
      'phone': phone,
      'pin': pin,
      'device': device,
    }),
  );

  Future<MeInfo> me() async => MeInfo.fromJson(await api.get('/me'));

  /// current vide : premier code secret (passage en mode sans vérification).
  Future<MeInfo> changePin(String current, String next) async =>
      MeInfo.fromJson(
        await api.post('/auth/pin', {
          if (current.isNotEmpty) 'current_pin': current,
          'new_pin': next,
        }),
      );

  /// Nom du magasin (Réglages v4, remplacé par l'écran Mon magasin).
  Future<String> updateShopName(String name) async {
    final r = await api.put('/stores/current', {'name': name});
    return ((r['store'] as Map?)?['name'] as String?) ?? name;
  }

  Future<void> logout() => api.post('/auth/logout');

  Future<void> deleteAccount(String pin) =>
      api.delete('/me', {if (pin.isNotEmpty) 'pin': pin});

  AuthResult result(Map<String, dynamic> r) =>
      AuthResult(token: r['token'] as String, me: MeInfo.fromJson(r));
}
