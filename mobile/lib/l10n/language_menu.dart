import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'locale_controller.dart';
import 'strings.dart';

/// Menu déroulant de langue : « Français » / « English », chaque nom écrit dans sa langue.
/// Le choix est gardé sur le téléphone et tout l'écran passe dans la langue choisie.
class LanguageMenu extends ConsumerWidget {
  const LanguageMenu({super.key, this.compact = false});

  /// Version courte (FR / EN) pour l'en-tête du premier écran.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(localeProvider);
    return DropdownButtonHideUnderline(
      child: DropdownButton<Locale>(
        key: const Key('language-menu'),
        value: current,
        icon: const Icon(Icons.expand_more),
        borderRadius: BorderRadius.circular(8),
        style: const TextStyle(
          fontSize: 17,
          color: AppColors.text,
          fontWeight: FontWeight.w600,
        ),
        selectedItemBuilder: compact
            ? (context) => [
                for (final l in supportedAppLocales)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.language,
                        size: 20,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 6),
                      Text(l.languageCode.toUpperCase()),
                    ],
                  ),
              ]
            : null,
        items: [
          for (final l in supportedAppLocales)
            DropdownMenuItem(
              value: l,
              child: Text(
                S.forLocale(l).languageName,
                key: Key('language-${l.languageCode}'),
              ),
            ),
        ],
        onChanged: (l) {
          if (l != null) ref.read(localeProvider.notifier).set(l);
        },
      ),
    );
  }
}
