import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();

  // Erreurs d'affichage (widgets) : montrées en développement, envoyées au serveur dans tous les cas.
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    container
        .read(errorReporterProvider)
        .record('flutter', details.exception, details.stack);
  };
  // Erreurs non rattrapées ailleurs (Future sans catch, plugin...).
  PlatformDispatcher.instance.onError = (error, stack) {
    container.read(errorReporterProvider).record('async', error, stack);
    return true;
  };

  runApp(
    UncontrolledProviderScope(container: container, child: const SellamApp()),
  );
}
