import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../store_api.dart';

/// Invitations reçues : accepter ou refuser.
class InvitationsScreen extends ConsumerWidget {
  const InvitationsScreen({super.key});

  Future<void> _answer(
    BuildContext context,
    WidgetRef ref,
    Invitation i, {
    required bool accept,
  }) async {
    final api = ref.read(storeApiProvider);
    try {
      if (accept) {
        final me = await api.accept(i.id);
        await ref.read(sessionProvider.notifier).applyMe(me);
        if (!context.mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Bienvenue chez ${i.storeName} !')),
        );
        context.go(Routes.today);
      } else {
        await api.decline(i.id);
        await ref.read(sessionProvider.notifier).refresh();
        ref.invalidate(myInvitationsProvider);
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(messageFor(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(myInvitationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Invitations')),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(
            message: e is ApiException ? messageFor(e) : '$e',
            onRetry: () => ref.invalidate(myInvitationsProvider),
          ),
        ),
        data: (items) => items.isEmpty
            ? const Center(
                child: Text(
                  'Aucune invitation pour le moment.',
                  style: TextStyle(color: AppColors.muted),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final i in items)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${i.storeName} vous invite comme ${roleLabel(i.role).toLowerCase()}.',
                              style: const TextStyle(fontSize: 17),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () => _answer(context, ref, i, accept: false),
                                    child: const Text('Refuser'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => _answer(context, ref, i, accept: true),
                                    child: const Text('Accepter'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
