import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_api.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_account.dart';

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

String get noNetworkMessage => S.current.noNetwork;

String get serverDownMessage => S.current.serverDown;

/// Phrase courte à montrer pour une erreur d'API.
String messageFor(ApiException e) {
  if (e.isNetwork) return noNetworkMessage;
  // Panne du serveur : jamais de message technique (SQL, trace) devant le commerçant.
  if ((e.status ?? 0) >= 500) return serverDownMessage;
  return switch (e.code) {
    'weak_pin' => S.current.weakPin,
    'wrong_pin' => S.current.wrongPin,
    'locked' => e.message ?? S.current.tooManyTries,
    'invalid_phone' => S.current.invalidPhone,
    'phone_taken' => S.current.phoneTaken,
    'wrong_code' => S.current.wrongCode,
    'expired' => S.current.codeExpired,
    'too_soon' => S.current.tooSoon,
    'no_pin' =>
      S.current.noPin,
    'channel_disabled' ||
    'verification_required' => S.current.flowChanged,
    // Message du serveur seulement s'il porte un code métier (phrase écrite et traduite par Sellam) ;
    // jamais un message brut de Laravel (« No query results… », validation en anglais).
    _ => (e.code != null ? e.message : null) ?? S.current.genericError,
  };
}
