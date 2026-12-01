import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';
import '../telemetry/telemetry.dart';
import '../theme/app_theme.dart';
import 'router.dart';

class _Tab {
  const _Tab(this.icon, this.selectedIcon, this.label, this.telemetry);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final String telemetry;
}

const _tabs = [
  _Tab(Icons.today_outlined, Icons.today, "Aujourd'hui", 'today'),
  _Tab(Icons.person_outline, Icons.person, 'On me doit', 'debts'),
  _Tab(Icons.inventory_2_outlined, Icons.inventory_2, 'Articles', 'articles'),
  _Tab(Icons.more_horiz, Icons.more_horiz, 'Plus', 'more'),
];

/// Barre du bas des maquettes : deux onglets, le "+" central (Nouvelle vente), deux onglets.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    void go(int i) {
      trackWith(ref.read(telemetryProvider), 'tab_viewed', {'tab': _tabs[i].telemetry});
      shell.goBranch(i, initialLocation: i == shell.currentIndex);
    }

    Widget tab(int i) {
      final t = _tabs[i];
      final selected = shell.currentIndex == i;
      final color = selected ? AppColors.violet : AppColors.muted;
      return Expanded(
        child: InkWell(
          onTap: () => go(i),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(selected ? t.selectedIcon : t.icon, color: color, size: 26),
                // Petit écran, grande police : le libellé rétrécit au lieu de déborder.
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    t.label,
                    maxLines: 1,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: shell,
      bottomNavigationBar: Material(
        color: AppColors.bg,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                tab(0),
                tab(1),
                Expanded(
                  child: Center(
                    child: Semantics(
                      button: true,
                      label: 'Nouvelle vente',
                      child: Material(
                        color: AppColors.violet,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push(Routes.newSale),
                          child: const Tooltip(
                            message: 'Nouvelle vente',
                            child: SizedBox(
                              width: 52,
                              height: 52,
                              child: Icon(Icons.add, color: AppColors.white, size: 30),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                tab(2),
                tab(3),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
