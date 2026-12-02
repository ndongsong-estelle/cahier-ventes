import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor, normalizePhone;
import '../../account/ui/widgets.dart';
import '../store_api.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_account.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_store.dart';

String get inviteButton => S.current.inviteMember;

/// Collaborateurs du magasin (propriétaire) : inviter, changer le rôle, retirer.
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key});

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function() action,
  ) async {
    try {
      await action();
      ref.invalidate(teamProvider);
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(messageFor(e))));
      }
    }
  }

  Future<void> _memberActions(
    BuildContext context,
    WidgetRef ref,
    Member m,
  ) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final role in const ['MANAGER', 'SELLER'])
              ListTile(
                leading: Icon(
                  m.role == role ? Icons.radio_button_checked : Icons.radio_button_off,
                ),
                title: Text(roleLabel(role)),
                onTap: () => Navigator.pop(context, role),
              ),
            ListTile(
              leading: const Icon(Icons.person_remove_outlined, color: AppColors.coralDark),
              title: Text(
                context.s.removeFromShop,
                style: TextStyle(color: AppColors.coralDark),
              ),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (choice == null || !context.mounted) return;
    final api = ref.read(storeApiProvider);
    if (choice == 'remove') {
      await _run(context, ref, () => api.remove(m.id));
    } else if (choice != m.role) {
      await _run(context, ref, () => api.changeRole(m.id, choice));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(teamProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.s.team)),
      body: team.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(
            message: e is ApiException ? messageFor(e) : '$e',
            onRetry: () => ref.invalidate(teamProvider),
          ),
        ),
        data: (t) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final m in t.members)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(m.name ?? m.phone),
                  subtitle: Text(roleLabel(m.role)),
                  trailing: m.role == 'OWNER' ? null : const Icon(Icons.more_vert),
                  onTap: m.role == 'OWNER'
                      ? null
                      : () => _memberActions(context, ref, m),
                ),
              ),
            if (t.invitations.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(context.s.sentInvitations, style: Theme.of(context).textTheme.titleMedium),
              for (final i in t.invitations)
                Card(
                  color: AppColors.tint,
                  child: ListTile(
                    leading: const Icon(Icons.schedule_send_outlined),
                    title: Text(i.phone),
                    subtitle: Text(context.s.rolePending(roleLabel(i.role))),
                    trailing: TextButton(
                      onPressed: () => _run(
                        context,
                        ref,
                        () => ref.read(storeApiProvider).cancelInvitation(i.id),
                      ),
                      child: Text(context.s.cancel),
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 20),
            if (t.full)
              Text(
                context.s.maxMembers(t.maxMembers),
                style: const TextStyle(color: AppColors.muted),
              )
            else
              BigButton(
                label: inviteButton,
                icon: Icons.person_add_alt,
                onPressed: () async {
                  final done = await showDialog<bool>(
                    context: context,
                    builder: (_) => const InviteDialog(),
                  );
                  if (done == true) ref.invalidate(teamProvider);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Numéro + rôle, puis "Inviter".
class InviteDialog extends ConsumerStatefulWidget {
  const InviteDialog({super.key});

  @override
  ConsumerState<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends ConsumerState<InviteDialog> {
  final _phone = TextEditingController();
  String _role = 'SELLER';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _invite() async {
    final phone = normalizePhone(_phone.text);
    if (phone == null) {
      setState(() => _error = context.s.invalidPhone);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(storeApiProvider).invite(phone, _role);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.s.invite),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: context.s.number,
              prefixText: '+237 ',
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final role in const ['SELLER', 'MANAGER'])
                ChoiceChip(
                  label: Text(roleLabel(role)),
                  selected: _role == role,
                  onSelected: (_) => setState(() => _role = role),
                ),
            ],
          ),
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: Text(context.s.close),
      ),
      FilledButton(
        onPressed: _busy ? null : _invite,
        child: Text(context.s.invite),
      ),
    ],
  );
}
