import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/session.dart';
import '../../core/auth/weak_pin.dart';
import '../../core/config/app_config.dart';
import '../../core/providers.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../account/account_flow.dart' show messageFor;
import '../account/ui/support.dart';
import '../account/ui/widgets.dart';
import '../store/store_api.dart';

const helpLabel = "Aide sur WhatsApp";
const changePinLabel = 'Changer mon code secret';
const deleteAccountLabel = 'Supprimer mon compte';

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

  Future<void> _changePin(BuildContext context, WidgetRef ref) async {
    final pins = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _PinDialog(),
    );
    if (pins == null || !context.mounted) return;
    try {
      final me = await ref.read(authApiProvider).changePin(pins.$1, pins.$2);
      await ref.read(sessionProvider.notifier).applyMe(me);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Code secret changé.')));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageFor(e))));
      }
    }
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final hasPin = ref.read(sessionProvider).hasPin;
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => _DeleteDialog(askPin: hasPin),
    );
    if (pin == null || !context.mounted) return;
    try {
      await ref.read(authApiProvider).deleteAccount(pin);
      await ref.read(sessionProvider.notifier).deleted();
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.isNetwork ? 'Il faut internet pour supprimer votre compte.' : messageFor(e))),
        );
      }
    }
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
            Icons.support_agent_outlined,
            helpLabel,
            () => contactSupport(
              ref,
              "Bonjour, j'ai besoin d'aide avec Sellam Now. Mon numéro : ${s.phone ?? ''}",
            ),
          ),
          if (s.hasPin)
            tile(Icons.pin_outlined, changePinLabel, () => _changePin(context, ref)),
          tile(
            Icons.privacy_tip_outlined,
            'Confidentialité',
            () => ref.read(urlOpenerProvider)(Uri.parse('${AppConfig.siteUrl}/confidentialite')),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout),
            label: const Text('Se déconnecter'),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.coralDark),
            onPressed: () => _deleteAccount(context, ref),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text(deleteAccountLabel),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text(
              'Sellam Now, par Ladons',
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          const Center(
            child: Text(
              'Version ${AppConfig.appVersion}',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

/// Code actuel + nouveau code (saisi deux fois, codes faibles refusés).
class _PinDialog extends StatefulWidget {
  const _PinDialog();

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _again.dispose();
    super.dispose();
  }

  void _ok() {
    final problem = switch (true) {
      _ when !RegExp(r'^\d{4}$').hasMatch(_next.text) => 'Le code secret a 4 chiffres.',
      _ when isWeakPin(_next.text) => 'Choisissez un code plus difficile à deviner.',
      _ when _next.text != _again.text => 'Les deux codes ne sont pas pareils.',
      _ => null,
    };
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.pop(context, (_current.text, _next.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text(changePinLabel),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PinField(label: 'Code actuel', controller: _current),
          PinField(label: 'Nouveau code', controller: _next),
          PinField(label: 'Encore une fois', controller: _again),
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
      FilledButton(onPressed: _ok, child: const Text('Changer')),
    ],
  );
}

/// Confirmation (avec le code secret s'il existe). Renvoie le code, ou "" sans code.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog({required this.askPin});
  final bool askPin;

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Supprimer votre compte ?'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Votre compte est effacé. Si vous êtes seul dans votre magasin, le magasin et ses ventes sont effacés aussi.',
        ),
        if (widget.askPin) PinField(label: 'Votre code secret', controller: _pin),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Garder mon compte')),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.coralDark),
        onPressed: () => Navigator.pop(context, widget.askPin ? _pin.text : ''),
        child: const Text('Supprimer'),
      ),
    ],
  );
}
