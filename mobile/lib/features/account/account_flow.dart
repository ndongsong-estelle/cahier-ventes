import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_api.dart';

/// Ce que l'on sait pendant le parcours de connexion.
class AccountFlow {
  const AccountFlow({
    this.phone = '',
    this.config = const AuthConfig(mode: 'none'),
    this.exists = false,
    this.temporaryPin,
  });

  final String phone;
  final AuthConfig config;
  final bool exists;

  /// Code provisoire donné par l'aide, à remplacer juste après la connexion.
  final String? temporaryPin;

  AccountFlow copyWith({
    String? phone,
    AuthConfig? config,
    bool? exists,
    String? temporaryPin,
  }) => AccountFlow(
    phone: phone ?? this.phone,
    config: config ?? this.config,
    exists: exists ?? this.exists,
    temporaryPin: temporaryPin ?? this.temporaryPin,
  );
}

class AccountFlowController extends Notifier<AccountFlow> {
  @override
  AccountFlow build() => const AccountFlow();

  void update(AccountFlow Function(AccountFlow) change) =>
      state = change(state);
}

final accountFlowProvider =
    NotifierProvider<AccountFlowController, AccountFlow>(
      AccountFlowController.new,
    );

/// Numéro saisi → +2376XXXXXXXX, ou null.
String? normalizePhone(String raw) {
  var d = raw.replaceAll(RegExp(r'\D'), '');
  if (d.startsWith('00')) d = d.substring(2);
  if (d.length == 9) d = '237$d';
  return RegExp(r'^2376\d{8}$').hasMatch(d) ? '+$d' : null;
}

const noNetworkMessage =
    'Il faut internet pour ouvrir votre compte. Réessayez quand vous avez du réseau.';

const serverDownMessage =
    'Le service est momentanément indisponible. Réessayez dans un instant.';

/// Phrase courte à montrer pour une erreur d'API.
String messageFor(ApiException e) {
  if (e.isNetwork) return noNetworkMessage;
  // Panne du serveur : jamais de message technique (SQL, trace) devant le commerçant.
  if ((e.status ?? 0) >= 500) return serverDownMessage;
  return switch (e.code) {
    'weak_pin' => 'Choisissez un code plus difficile à deviner.',
    'wrong_pin' => "Ce n'est pas le bon code secret.",
    'locked' => e.message ?? "Trop d'essais. Réessayez dans 15 minutes.",
    'invalid_phone' => 'Ce numéro ne semble pas correct.',
    'phone_taken' => 'Ce numéro a déjà un compte. Connectez-vous.',
    'wrong_code' => 'Ce code ne marche pas. Vérifiez le SMS.',
    'expired' => 'Ce code a expiré. Demandez-en un nouveau.',
    'too_soon' => 'Patientez une minute avant de demander un nouveau code.',
    'no_pin' =>
      "Ce compte n'a pas de code secret. Contactez l'aide sur WhatsApp.",
    'channel_disabled' ||
    'verification_required' => 'La connexion a changé. Recommencez, s’il vous plaît.',
    _ => e.message ?? 'Un problème est survenu. Réessayez.',
  };
}
