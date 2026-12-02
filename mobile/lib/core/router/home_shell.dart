import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'router.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_common.dart';

class _Tab {
  const _Tab(this.icon, this.selectedIcon, this.label);
  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

List<_Tab> get _tabs => [
  _Tab(Icons.home_outlined, Icons.home, S.current.tabHome),
  _Tab(Icons.inventory_2_outlined, Icons.inventory_2, S.current.tabProducts),
  _Tab(Icons.people_outline, Icons.people, S.current.tabCustomers),
  _Tab(Icons.more_horiz, Icons.more_horiz, S.current.tabMore),
];

/// Barre du bas des maquettes : deux onglets, le "+" central (Nouvelle vente), deux onglets.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    void go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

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
                      label: context.s.newSale,
                      child: Material(
                        color: AppColors.violet,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => context.push(Routes.newSale),
                          child: Tooltip(
                            message: context.s.newSale,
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
