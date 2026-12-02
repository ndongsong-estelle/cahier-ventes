import 'package:flutter/foundation.dart' show SynchronousFuture;
import 'package:material_ui/material_ui.dart';

/// Textes de l'app en français et en anglais, côte à côte : t('français', 'English').
///
/// Une traduction ne peut pas manquer (les deux sont obligatoires). Les textes sont regroupés par
/// fonction dans des extensions (s_account.dart, s_sales.dart...). Dans un widget : `context.s.save` ;
/// hors widget (messages d'erreur, notifications) : `S.current`.
///
/// Anglais : vocabulaire du commerce (shop, product, stock, sale, discount, cost price, profit,
/// customer credit, collected, receipt). Français : vouvoiement.
class S {
  const S._(this.isEn);

  static const fr = S._(false);
  static const en = S._(true);

  /// Langue en cours, pour le code sans BuildContext. Mise à jour par [SDelegate].
  static S current = fr;

  static S of(BuildContext context) =>
      Localizations.of<S>(context, S) ?? current;

  static S forLocale(Locale locale) => locale.languageCode == 'en' ? en : fr;

  final bool isEn;

  String get code => isEn ? 'en' : 'fr';

  /// Choisit la version de la langue courante.
  String t(String fr, String en) => isEn ? en : fr;

  /// Nom de la langue, écrit dans cette langue (menu de langue).
  String get languageName => t('Français', 'English');
  String get language => t('Langue', 'Language');
}

class SDelegate extends LocalizationsDelegate<S> {
  const SDelegate();

  @override
  bool isSupported(Locale locale) =>
      const ['fr', 'en'].contains(locale.languageCode);

  @override
  Future<S> load(Locale locale) =>
      SynchronousFuture(S.current = S.forLocale(locale));

  @override
  bool shouldReload(SDelegate old) => false;
}

extension SContext on BuildContext {
  S get s => S.of(this);
}
