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
import '../../l10n/language_menu.dart';
import '../../l10n/s_verify.dart';
import '../home/verify_number.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_account.dart';
import '../../l10n/s_common.dart';
import '../../l10n/s_more.dart';
import '../../l10n/s_store.dart';

String get helpLabel => S.current.helpWhatsapp;
String get changePinLabel => S.current.changePin;
String get deleteAccountLabel => S.current.deleteAccount;

/// Onglet Plus : magasin, collaborateurs, invitations, compte (menus selon le rôle).
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.s.logoutQuestion),
        content: Text(
          context.s.logoutExplain,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.s.stay),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.s.logout),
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
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.s.pinChanged)));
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
          SnackBar(content: Text(e.isNetwork ? context.s.deleteNeedsNetwork : messageFor(e))),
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
      appBar: AppBar(title: Text(context.s.tabMore)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            s.shopName ?? context.s.myShop,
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
              context.s.invitations,
              () => context.push(Routes.invitations),
              subtitle: context.s.invitationsWaiting(s.pendingInvitations),
              color: AppColors.tint,
            ),
          tile(
            Icons.storefront_outlined,
            context.s.myShop,
            () => context.push(Routes.store),
          ),
          if (s.can('members.manage'))
            tile(
              Icons.group_outlined,
              context.s.team,
              () => context.push(Routes.members),
            ),
          if (s.can('export'))
            tile(
              Icons.download_outlined,
              context.s.export,
              () => context.push(Routes.exports),
            ),
          tile(
            Icons.support_agent_outlined,
            helpLabel,
            () => contactSupport(
              ref,
              context.s.supportHelp(s.phone ?? ''),
            ),
          ),
          if (s.isOwner && !s.phoneCheck.verified)
            tile(
              Icons.verified_user_outlined,
              context.s.verifyMyNumberTitle,
              () => verifyOnWhatsapp(context, ref),
              subtitle: context.s.verifyHint,
              color: AppColors.tint,
            ),
          if (s.hasPin)
            tile(Icons.pin_outlined, changePinLabel, () => _changePin(context, ref)),
          Card(
            child: ListTile(
              leading: const Icon(Icons.language, color: AppColors.violet),
              title: Text(context.s.language),
              trailing: const LanguageMenu(),
            ),
          ),
          tile(
            Icons.privacy_tip_outlined,
            context.s.privacy,
            () => ref.read(urlOpenerProvider)(Uri.parse('${AppConfig.siteUrl}${context.s.privacyPath}')),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _logout(context, ref),
            icon: const Icon(Icons.logout),
            label: Text(context.s.logout),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: AppColors.coralDark),
            onPressed: () => _deleteAccount(context, ref),
            icon: const Icon(Icons.delete_forever_outlined),
            label: Text(deleteAccountLabel),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              context.s.appByLadons,
              style: TextStyle(color: AppColors.muted),
            ),
          ),
          Center(
            child: Text(
              context.s.version(AppConfig.appVersion),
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
      _ when !RegExp(r'^\d{4}$').hasMatch(_next.text) => context.s.pinFourDigits,
      _ when isWeakPin(_next.text) => context.s.weakPin,
      _ when _next.text != _again.text => context.s.pinsDiffer,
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
    title: Text(changePinLabel),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PinField(label: context.s.currentPin, controller: _current),
          PinField(label: context.s.newPin, controller: _next),
          PinField(label: context.s.onceAgain, controller: _again),
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.s.close)),
      FilledButton(onPressed: _ok, child: Text(context.s.change)),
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
    title: Text(context.s.deleteAccountQuestion),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.s.deleteAccountExplain,
        ),
        if (widget.askPin) PinField(label: context.s.yourPin, controller: _pin),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.s.keepAccount)),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.coralDark),
        onPressed: () => Navigator.pop(context, widget.askPin ? _pin.text : ''),
        child: Text(context.s.delete),
      ),
    ],
  );
}
