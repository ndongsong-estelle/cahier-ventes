import 'dart:io' show Platform;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import '../db/settings_store.dart';
import '../providers.dart';
import 'auth_api.dart';
import 'token_store.dart';

enum SessionStatus { loading, loggedOut, loggedIn }

class SessionState {
  const SessionState(
    this.status, {
    this.shopName,
    this.phone,
    this.mustChangePin = false,
    this.needsPin = false,
    this.role,
    this.permissions = const [],
    this.pendingInvitations = 0,
    this.subscription = 'trial',
    this.salesBlocked = false,
    this.notice,
  });

  final SessionStatus status;

  /// Nom du magasin courant.
  final String? shopName;
  final String? phone;
  final bool mustChangePin;

  /// Mode sans vérification et pas encore de code secret : demandé une fois.
  final bool needsPin;

  /// OWNER | MANAGER | SELLER
  final String? role;
  final List<String> permissions;
  final int pendingInvitations;

  /// Abonnement du magasin : trial | active | expired ; ventes bloquées après la grâce.
  final String subscription;
  final bool salesBlocked;

  /// Message à afficher sur C1 (ex. compte ouvert ailleurs).
  final String? notice;

  bool get isLoggedIn => status == SessionStatus.loggedIn;

  bool can(String permission) => permissions.contains(permission);

  bool get isOwner => role == 'OWNER';

  SessionState copyWith({
    String? shopName,
    bool? mustChangePin,
    bool? needsPin,
    String? role,
    List<String>? permissions,
    int? pendingInvitations,
  }) => SessionState(
    status,
    shopName: shopName ?? this.shopName,
    phone: phone,
    mustChangePin: mustChangePin ?? this.mustChangePin,
    needsPin: needsPin ?? this.needsPin,
    role: role ?? this.role,
    permissions: permissions ?? this.permissions,
    pendingInvitations: pendingInvitations ?? this.pendingInvitations,
    subscription: subscription,
    salesBlocked: salesBlocked,
    notice: notice,
  );
}

const otherPhoneNotice = 'Votre compte est ouvert sur un autre téléphone.';

/// Hook appelé après une connexion réussie (restauration de la copie, T-07).
typedef AfterLogin = Future<void> Function(
  Ref ref, {
  required bool sameAccount,
});

/// Après connexion : copie du serveur restaurée, ou cahier local envoyé s'il est plus récent.
final afterLoginProvider = Provider<AfterLogin?>(
  (ref) =>
      (ref, {required sameAccount}) =>
          ref.read(backupServiceProvider).afterLogin(sameAccount: sameAccount),
);

const restoringMessage = 'Récupération de votre cahier…';

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() {
    Future.microtask(_restore);
    return const SessionState(SessionStatus.loading);
  }

  SettingsStore get _settings => ref.read(settingsStoreProvider);
  TokenStore get _tokens => ref.read(tokenStoreProvider);

  Future<void> _restore() async {
    await deviceId();
    final token = await _tokens.read(SecureKey.token);
    final userId = await _settings.get(SettingKey.userId);
    if (token != null && userId != null) {
      final perms = await _settings.get(SettingKey.permissions);
      state = SessionState(
        SessionStatus.loggedIn,
        shopName: await _settings.get(SettingKey.shopName),
        phone: await _settings.get(SettingKey.phone),
        role: await _settings.get(SettingKey.role),
        permissions: perms == null || perms.isEmpty ? const [] : perms.split(','),
      );
      // Rôle, invitations et code secret à jour dès que le réseau répond.
      Future.microtask(refresh);
    } else {
      state = const SessionState(SessionStatus.loggedOut);
    }
  }

  /// device_id (UUID) créé au premier lancement.
  Future<String> deviceId() async {
    var id = await _settings.get(SettingKey.deviceId);
    if (id == null) {
      id = const Uuid().v4();
      await _settings.set(SettingKey.deviceId, id);
      await _settings.set(
        SettingKey.installedAt,
        DateTime.now().toUtc().toIso8601String(),
      );
    }
    return id;
  }

  Future<Map<String, dynamic>> deviceInfo() async => {
    'id': await deviceId(),
    'app_version': AppConfig.appVersion,
    'android_version': _androidVersion(),
    'model': null,
  };

  String? _androidVersion() {
    try {
      // Chaîne libre et parfois longue (empreinte du build) : le serveur garde 30 caractères.
      final v = Platform.operatingSystemVersion.trim();
      return v.length > 30 ? v.substring(0, 30) : v;
    } catch (_) {
      return null;
    }
  }

  /// Enregistre la session. Si le cahier local est celui d'un autre compte, il est effacé d'abord.
  Future<void> signedIn(AuthResult result) async {
    final previous = await _settings.get(SettingKey.userId);
    final sameAccount = previous == null || previous == result.user.id;
    if (!sameAccount) {
      final device = await deviceId();
      final installed = await _settings.get(SettingKey.installedAt);
      await ref.read(databaseProvider).wipe();
      await _settings.set(SettingKey.deviceId, device);
      await _settings.set(SettingKey.installedAt, installed);
      await _tokens.write(SecureKey.pinHash, null);
      await _tokens.write(SecureKey.pinSalt, null);
    }
    await _tokens.write(SecureKey.token, result.token);
    await _settings.set(SettingKey.userId, result.user.id);
    await _settings.set(SettingKey.phone, result.user.phone);
    await _saveMe(result.me);

    final hook = ref.read(afterLoginProvider);
    if (hook != null) {
      state = const SessionState(
        SessionStatus.loading,
        notice: restoringMessage,
      );
      try {
        await hook(ref, sameAccount: previous == result.user.id);
      } catch (_) {
        // Sans réseau ou copie abîmée : on continue, la copie sera retentée plus tard.
      }
    }

    state = _stateFrom(result.me, phone: result.user.phone);
  }

  SessionState _stateFrom(MeInfo me, {String? phone}) => SessionState(
    SessionStatus.loggedIn,
    shopName: me.store?.name,
    phone: phone ?? me.user.phone,
    mustChangePin: me.mustChangePin,
    needsPin: me.needsPin,
    role: me.role,
    permissions: me.permissions,
    pendingInvitations: me.pendingInvitations,
    subscription: me.store?.subscription ?? 'trial',
    salesBlocked: me.store?.salesBlocked ?? false,
  );

  Future<void> _saveMe(MeInfo me) async {
    await _settings.set(SettingKey.shopName, me.store?.name);
    await _settings.set(SettingKey.storeId, me.store?.id);
    await _settings.set(SettingKey.role, me.role);
    await _settings.set(SettingKey.permissions, me.permissions.join(','));
  }

  /// Relit /me (rôle changé, invitation reçue, mode changé). Sans réseau : on garde l'état.
  Future<void> refresh() async {
    if (!state.isLoggedIn) return;
    try {
      final me = await ref.read(authApiProvider).me();
      await _saveMe(me);
      if (state.isLoggedIn) state = _stateFrom(me, phone: state.phone);
    } catch (_) {
      // Hors ligne ou serveur indisponible : les dernières valeurs restent.
    }
  }

  /// Après acceptation d'une invitation ou changement de code.
  Future<void> applyMe(MeInfo me) async {
    await _saveMe(me);
    state = _stateFrom(me, phone: state.phone);
  }

  void pinChanged() {
    state = state.copyWith(mustChangePin: false, needsPin: false);
  }

  Future<void> shopNameChanged(String name) async {
    await _settings.set(SettingKey.shopName, name);
    state = state.copyWith(shopName: name);
  }

  /// 401 : on efface le token, on garde le cahier, on revient à C1.
  Future<void> expired() async {
    if (state.status == SessionStatus.loggedOut) return;
    await _tokens.write(SecureKey.token, null);
    state = const SessionState(
      SessionStatus.loggedOut,
      notice: otherPhoneNotice,
    );
  }

  /// Se déconnecter : le cahier reste sur le téléphone jusqu'à la prochaine connexion.
  Future<void> loggedOut() async {
    await _tokens.write(SecureKey.token, null);
    state = const SessionState(SessionStatus.loggedOut);
  }

  /// Compte supprimé : tout est effacé du téléphone.
  Future<void> deleted() async {
    await _tokens.write(SecureKey.token, null);
    await _tokens.write(SecureKey.pinHash, null);
    await _tokens.write(SecureKey.pinSalt, null);
    final device = await deviceId();
    await ref.read(databaseProvider).wipe();
    await _settings.set(SettingKey.deviceId, device);
    state = const SessionState(SessionStatus.loggedOut);
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
