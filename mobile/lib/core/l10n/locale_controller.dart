import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';

/// Langues de l'app : français (par défaut) et anglais.
const supportedAppLocales = [Locale('fr'), Locale('en')];

/// Langue choisie dans Plus > Langue, gardée sur le téléphone.
/// Sans choix : anglais si le téléphone est en anglais, sinon français.
class LocaleController extends Notifier<Locale> {
  static const settingKey = 'locale';

  @override
  Locale build() {
    _load();
    return _fromCode(PlatformDispatcher.instance.locale.languageCode);
  }

  Future<void> _load() async {
    final saved = await ref.read(settingsStoreProvider).get(settingKey);
    if (saved != null) state = _fromCode(saved);
  }

  Future<void> set(Locale locale) async {
    state = _fromCode(locale.languageCode);
    await ref.read(settingsStoreProvider).set(settingKey, state.languageCode);
  }

  static Locale _fromCode(String code) =>
      code == 'en' ? const Locale('en') : const Locale('fr');
}

final localeProvider = NotifierProvider<LocaleController, Locale>(
  LocaleController.new,
);
