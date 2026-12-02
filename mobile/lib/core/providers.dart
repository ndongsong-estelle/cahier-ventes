import 'dart:io' show Platform;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api/api_client.dart';
import 'auth/auth_api.dart';
import 'auth/session.dart';
import 'auth/token_store.dart';
import 'config/app_config.dart';
import 'db/database.dart';
import 'db/settings_store.dart';
import '../l10n/locale_controller.dart';
import 'photos/photo_service.dart';
import 'telemetry/error_reporter.dart';
import 'ui/contact.dart';
import 'ui/share.dart';

/// Base locale : réglages, file « En attente d'envoi », cache. Remplacée dans les tests (NativeDatabase.memory()).
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final tokenStoreProvider = Provider<TokenStore>(
  (ref) => const SecureTokenStore(),
);

final settingsStoreProvider = Provider<SettingsStore>(
  (ref) => SettingsStore(ref.watch(databaseProvider)),
);

/// Remplacé dans les tests par un faux adaptateur HTTP.
final httpAdapterProvider = Provider<HttpClientAdapter?>((ref) => null);

final apiClientProvider = Provider<ApiClient>((ref) {
  final tokens = ref.watch(tokenStoreProvider);
  final settings = ref.watch(settingsStoreProvider);
  return ApiClient(
    baseUrl: AppConfig.apiUrl,
    token: () => tokens.read(SecureKey.token),
    onServerTime: (server) {
      final offset = server.difference(DateTime.now()).inSeconds;
      settings.set(SettingKey.clockOffsetSeconds, '$offset');
    },
    onUnauthorized: () => ref.read(sessionProvider.notifier).expired(),
    headers: () => {
      'X-App-Version': AppConfig.appVersion,
      'X-Platform': platformName,
      'X-App-Locale': ref.read(localeProvider).languageCode,
    },
    adapter: ref.watch(httpAdapterProvider),
  );
});

/// « android 13 », court, pour les journaux.
final String platformName = () {
  try {
    final version = RegExp(r'\d+(\.\d+)?')
        .firstMatch(Platform.operatingSystemVersion)
        ?.group(0);
    return [Platform.operatingSystem, ?version].join(' ');
  } catch (_) {
    return 'unknown';
  }
}();

/// Rapporteur d'erreurs : plantages, erreurs asynchrones, réponses 5xx (voir main.dart).
final errorReporterProvider = Provider<ErrorReporter>((ref) {
  final settings = ref.watch(settingsStoreProvider);
  final api = ref.watch(apiClientProvider);
  final reporter = ErrorReporter(
    settings: settings,
    send: (body) => api.post(ApiClient.clientErrorsPath, body),
    context: () async => {
      'app_version': AppConfig.appVersion,
      'platform': platformName,
      'locale': ref.read(localeProvider).languageCode,
      'device_id': await settings.get(SettingKey.deviceId),
    },
  );
  // Le rapporteur s'abonne aux réponses 5xx (dans ce sens pour éviter une dépendance circulaire).
  api.onServerError = (e, stack) =>
      reporter.record('api', e, stack, requestId: e.requestId);
  ref.onDispose(() => api.onServerError = null);
  return reporter;
});

final authApiProvider = Provider<AuthApi>(
  (ref) => AuthApi(ref.watch(apiClientProvider)),
);

/// Petite valeur modifiable (remplace StateProvider).
class ValueController<T> extends Notifier<T> {
  ValueController(this._initial);
  final T _initial;

  @override
  T build() => _initial;

  void set(T value) => state = value;
}

/// Numéro WhatsApp de l'aide, renvoyé par GET /auth/config.
final supportWhatsappProvider =
    NotifierProvider<ValueController<String?>, String?>(
      () => ValueController<String?>(null),
    );

/// Remplacé dans les tests par un faux sélecteur de photos.
final photoServiceProvider = Provider<PhotoService>(
  (ref) => DevicePhotoService(),
);

/// Ouvre WhatsApp, le téléphone, une page web. Remplacé dans les tests.
final urlOpenerProvider = Provider<UrlOpener>((ref) => openExternal);

final sharerProvider = Provider<Sharer>((ref) => const SystemSharer());
