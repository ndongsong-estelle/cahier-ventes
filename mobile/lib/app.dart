import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/auth/session.dart';
import 'core/providers.dart';
import 'core/router/router.dart';
import 'core/theme/app_theme.dart';
import 'features/sales/sale_queue.dart';

class SellamApp extends ConsumerStatefulWidget {
  const SellamApp({super.key});

  @override
  ConsumerState<SellamApp> createState() => _SellamAppState();
}

class _SellamAppState extends ConsumerState<SellamApp> {
  final _refresh = ValueNotifier<int>(0);
  late final GoRouter _router = buildRouter(
    session: () => ref.read(sessionProvider),
    refresh: _refresh,
  );

  // Retour dans l'app : la file « En attente d'envoi » repart et le rôle est relu.
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () {
      ref.read(errorReporterProvider).flush();
      if (!ref.read(sessionProvider).isLoggedIn) return;
      ref.read(saleQueueProvider.notifier).flush();
      ref.read(sessionProvider.notifier).refresh();
    },
  );

  // Écran courant (modèle de route, sans identifiant) pour les rapports d'erreur.
  void _trackScreen() {
    final path = _router.routerDelegate.currentConfiguration.fullPath;
    if (path.isNotEmpty) ref.read(errorReporterProvider).setScreen(path);
  }

  @override
  void initState() {
    super.initState();
    _lifecycle;
    _router.routerDelegate.addListener(_trackScreen);
    // Rapports restés sur le téléphone (pas de réseau la dernière fois).
    Future.microtask(() => ref.read(errorReporterProvider).flush());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _router.routerDelegate.removeListener(_trackScreen);
    _router.dispose();
    _refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (before, now) {
      _refresh.value++;
      if (now.isLoggedIn && before?.isLoggedIn != true) {
        ref.read(saleQueueProvider.notifier).flush();
      }
    });
    return MaterialApp.router(
      title: 'Sellam Now',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: _router,
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
    );
  }
}
