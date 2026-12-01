import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:sellam_now/app.dart';
import 'package:sellam_now/core/auth/token_store.dart';
import 'package:sellam_now/core/backup/manual_backup.dart';
import 'package:sellam_now/core/db/database.dart';
import 'package:sellam_now/core/db/settings_store.dart';
import 'package:sellam_now/core/providers.dart';
import 'package:sellam_now/core/notifications/weekly_notification.dart';
import 'package:sellam_now/core/sync/sync_runner.dart';
import 'package:sellam_now/core/ui/share.dart';
import 'package:dio/dio.dart';
import 'package:drift/drift.dart' show DatabaseConnection, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show
        AxisDirection,
        ButtonStyleButton,
        FlutterError,
        Navigator,
        Scaffold,
        Scrollable,
        Size;

typedef Handler = (int, Object) Function(RequestOptions r);

/// Faux serveur : une réponse par "METHODE /chemin".
class FakeServer implements HttpClientAdapter {
  final Map<String, Handler> routes = {};
  final List<RequestOptions> calls = [];
  bool offline = false;

  void on(String route, Handler h) => routes[route] = h;

  int count(String route) =>
      calls.where((r) => '${r.method} ${r.path}' == route).length;

  Map<String, dynamic> lastBody(String route) {
    final r = calls.lastWhere((r) => '${r.method} ${r.path}' == route);
    return Map<String, dynamic>.from(r.data as Map);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    final key = '${options.method} ${options.path}';
    // Route exacte d'abord, puis sans la partie ?query.
    final h = routes[key] ?? routes[key.split('?').first];
    final (status, body) = h == null
        ? (404, <String, dynamic>{'message': 'absent'})
        : h(options);
    if (body is List<int>) {
      return ResponseBody.fromBytes(
        body,
        status,
        headers: {
          Headers.contentTypeHeader: ['application/gzip'],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({
        ...body as Map,
        'server_time': DateTime.now().toUtc().toIso8601String(),
      }),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class TestEnv {
  TestEnv() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  }

  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  final tokens = MemoryTokenStore();
  final server = FakeServer();

  List<Override> get overrides => [
    databaseProvider.overrideWithValue(db),
    tokenStoreProvider.overrideWithValue(tokens),
    httpAdapterProvider.overrideWithValue(server),
    syncRunnerProvider.overrideWithValue(NoopSyncRunner()),
    weeklyNotificationProvider.overrideWithValue(notifications),
    sharerProvider.overrideWithValue(sharer),
    manualBackupProvider.overrideWith(
      (ref) => ManualBackup(
        ref.watch(databaseProvider),
        photosDir: () async => Directory.systemTemp.createTemp('photos'),
        tempDir: () async => Directory.systemTemp.createTemp('copie'),
      ),
    ),
    filePickerProvider.overrideWithValue(picker),
    urlOpenerProvider.overrideWithValue((uri) async => opened.add(uri)),
  ];

  final picker = FakePicker();

  final notifications = FakeWeekly();
  final sharer = FakeSharer();

  late ProviderContainer container;

  Future<void> pump(WidgetTester tester) => pumpWith(tester, const []);

  Future<void> pumpWith(WidgetTester tester, List<Override> extra) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container = ProviderContainer(
          overrides: [...overrides, ...extra],
        ),
        child: const SellamApp(),
      ),
    );
    await settle(tester);
  }

  /// Connecte d'avance (token + user_id), comme après un premier lancement.
  Future<void> loggedIn({
    String userId = '1',
    String role = 'OWNER',
    List<String>? permissions,
  }) async {
    await tokens.write(SecureKey.token, 'tok');
    final s = ProviderContainer(overrides: overrides)
        .read(settingsStoreProvider);
    await s.set('user_id', userId);
    await s.set('shop_name', 'Chez Awa');
    await s.set('phone', '+237690123456');
    await s.set('role', role);
    await s.set('permissions', (permissions ?? permissionsFor(role)).join(','));
  }

  /// Stockage clé/valeur, utilisable avant le lancement de l'app.
  SettingsStore settingsForTest() =>
      ProviderContainer(overrides: overrides).read(settingsStoreProvider);

  /// URL ouvertes (WhatsApp, appel) à la place du vrai lanceur.
  final opened = <Uri>[];
}

/// pumpAndSettle avec les attentes de la base réelle.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pumpAndSettle();
  }
}

Map<String, dynamic> userJson({int id = 1, String shop = 'Chez Awa'}) => {
  'id': id,
  'phone': '+237690123456',
  'name': null,
  'phone_verified': false,
  'has_pin': true,
};

/// Permissions renvoyées par le serveur pour chaque rôle (App\Support\Permissions).
List<String> permissionsFor(String role) => switch (role) {
  'OWNER' => [
    ...permissionsFor('MANAGER'),
    'store.update',
    'members.manage',
    'margin',
    'export',
  ],
  'MANAGER' => [
    'products.view',
    'products.create',
    'products.update',
    'stock.adjust',
    'purchase_price',
    'sales.view_all',
    'sales.create',
    'sales.cancel',
    'payments.create',
    'customers.view',
    'customers.create',
    'customers.update',
    'dashboard.store',
  ],
  _ => [
    'products.view',
    'products.create',
    'sales.create',
    'payments.create',
    'customers.view',
    'customers.create',
  ],
};

Map<String, dynamic> storeJson({String name = 'Chez Awa', int id = 1}) => {
  'id': id,
  'name': name,
  'phone': '+237690123456',
  'address': null,
  'city': 'Yaoundé',
  'has_logo': false,
  'logo_url': null,
  'plan': 'essai',
  'plan_expires_at': null,
  'max_members': 3,
};

/// Réponse de /me (et, avec token, d'une connexion).
Map<String, dynamic> meJson({
  String? token,
  int id = 1,
  String role = 'OWNER',
  String shop = 'Chez Awa',
  bool mustChangePin = false,
  bool needsPin = false,
  int invitations = 0,
}) => {
  'token': ?token,
  'user': userJson(id: id),
  'store': storeJson(name: shop),
  'role': role,
  'permissions': permissionsFor(role),
  'pending_invitations': invitations,
  'must_change_pin': mustChangePin,
  'needs_pin': needsPin,
};

/// Retour à l'écran précédent (le bouton retour de material_ui n'est pas reconnu par pageBack).
Future<void> goBack(WidgetTester tester) async {
  // Le Navigator de l'écran affiché (le dernier Scaffold construit), pas celui d'un onglet caché.
  await Navigator.of(tester.element(find.byType(Scaffold).last)).maybePop();
  await settle(tester);
}

/// Touche le dernier widget qui porte ce texte (après l'avoir fait défiler à l'écran).
Future<void> tapText(WidgetTester tester, String text) async {
  await scrollTo(tester, text);
  final button = find.ancestor(
    of: find.text(text),
    matching: find.bySubtype<ButtonStyleButton>(),
  );
  final f = button.evaluate().isNotEmpty ? button.first : find.text(text).last;
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settle(tester);
}

/// Fait défiler l'écran jusqu'au texte (les listes ne construisent que ce qui est visible).
Future<void> scrollTo(WidgetTester tester, String text) async {
  if (find.text(text).evaluate().isEmpty) {
    for (final e in find.byType(Scrollable).evaluate()) {
      final sc = e.widget as Scrollable;
      if (sc.axisDirection != AxisDirection.down) continue;
      try {
        await tester.scrollUntilVisible(
          find.text(text),
          200,
          scrollable: find.byElementPredicate((x) => identical(x, e)),
          maxScrolls: 30,
        );
        break;
      } catch (_) {
        // Pas dans cette liste : on essaie la suivante.
      }
    }
  }
}

/// Petit téléphone : 360 × 640 dp, police à 130 %.
/// Renvoie une fonction qui arrête l'écoute et donne les erreurs de mise en page.
List<String> Function() smallPhone(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  final errors = <String>[];
  final old = FlutterError.onError;
  FlutterError.onError = (d) =>
      errors.add(d.toString().split('\n').take(8).join(' | '));
  addTearDown(() {
    tester.view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  return () {
    FlutterError.onError = old;
    return errors;
  };
}

/// Pas d'envoi automatique ni de minuterie pendant les tests d'écrans.
class NoopSyncRunner extends SyncRunner {
  NoopSyncRunner() : super(const []);

  @override
  void start() {}

  @override
  void resumed() {}
}

class FakeWeekly implements WeeklyNotification {
  int scheduled = 0;
  int cancelled = 0;

  @override
  Future<void> init({required void Function() onOpenBilan}) async {}

  @override
  Future<void> schedule() async => scheduled++;

  @override
  Future<void> cancel() async => cancelled++;
}

class FakeSharer implements Sharer {
  final images = <(Uint8List, String?)>[];
  final files = <String>[];

  @override
  Future<void> shareImage(
    Uint8List png, {
    required String name,
    String? text,
  }) async => images.add((png, text));

  @override
  Future<void> shareFile(String path, {String? text}) async => files.add(path);

  final pdfs = <(String, String?)>[];
  final shared = <String>[];

  @override
  Future<void> shareBytes(
    Uint8List bytes, {
    required String fileName,
    String? text,
  }) async => shared.add(fileName);

  @override
  Future<void> sharePdf(
    Uint8List pdf, {
    required String name,
    String? text,
  }) async => pdfs.add((name, text));
}

class FakePicker implements CahierFilePicker {
  String? next;

  @override
  Future<String?> pick() async => next;
}
