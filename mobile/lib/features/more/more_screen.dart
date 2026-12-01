import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/session.dart';
import '../../core/providers.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../store/store_api.dart';

/// Onglet Plus : magasin, collaborateurs, invitations, compte (menus selon le rôle).
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Se déconnecter ?'),
        content: const Text(
          'Rien n’est perdu : vous pourrez revenir avec votre numéro.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Rester'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authApiProvider).logout();
    } catch (_) {
      // Hors ligne : la session locale est fermée quand même.
    }
    await ref.read(sessionProvider.notifier).loggedOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    Widget tile(
      IconData icon,
      String label,
      VoidCallback onTap, {
      String? subtitle,
      Color? color,
    }) => Card(
      color: color,
      child: ListTile(
        leading: Icon(icon, color: AppColors.violet),
        title: Text(label),
        subtitle: subtitle == null ? null : Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Plus')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            s.shopName ?? 'Mon magasin',
            style: titleStyle(size: 22),
          ),
          if (s.role != null)
            Text(
              roleLabel(s.role!),
              style: const TextStyle(color: AppColors.muted),
            ),
          const SizedBox(height: 16),
          if (s.pendingInvitations > 0)
            tile(
              Icons.mail_outline,
              'Invitations',
              () => context.push(Routes.invitations),
              subtitle: s.pendingInvitations == 1
                  ? 'Une invitation vous attend'
                  : '${s.pendingInvitations} invitations vous attendent',
              color: AppColors.tint,
            ),
          tile(
            Icons.storefront_outlined,
            'Mon magasin',
            () => context.push(Routes.store),
          ),
          if (s.can('members.manage'))
            tile(
              Icons.group_outlined,
              'Collaborateurs',
              () => context.push(Routes.members),
            ),
          if (s.can('export'))
            tile(
              Icons.download_outlined,
              'Exporter',
              () => context.push(Routes.exports),
            ),
          tile(
            Icons.settings_outlined,
            'Réglages',
            () => context.push(Routes.settings),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Sellam Now, par Ladons',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    );
  }
}
