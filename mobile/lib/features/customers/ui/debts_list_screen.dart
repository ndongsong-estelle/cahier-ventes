import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../customers_api.dart';
import 'common.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_customers.dart';

Map<String, String> get filters => {'all': S.current.filterAll, 'open': S.current.filterOpen, 'settled': S.current.filterSettled};
String get sendReminderLabel => S.current.sendReminder;

/// Dettes clients : Toutes / En cours / Régularisées, total dû, rappels (maquette "Dettes").
class DebtsListScreen extends ConsumerWidget {
  const DebtsListScreen({super.key});

  Future<void> _remindSheet(BuildContext context, WidgetRef ref, List<DebtRow> rows) async {
    final targets = rows.where((r) => r.customer.phone != null && r.customer.balance > 0).toList();
    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: targets.isEmpty
            ? Padding(
                padding: EdgeInsets.all(24),
                child: Text(context.s.noDebtorPhone),
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final r in targets)
                    ListTile(
                      leading: const Icon(Icons.chat_outlined, color: AppColors.success),
                      title: Text(r.customer.name),
                      subtitle: Text(formatFcfa(r.customer.balance)),
                      onTap: () {
                        Navigator.pop(context);
                        sendReminder(ref, r.customer, r.customer.balance);
                      },
                    ),
                ],
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(debtFilterProvider);
    final debts = ref.watch(debtsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.s.customerDebts)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
            child: Wrap(
              spacing: 8,
              children: [
                for (final f in filters.entries)
                  ChoiceChip(
                    label: Text(f.value),
                    selected: filter == f.key,
                    onSelected: (_) => ref.read(debtFilterProvider.notifier).set(f.key),
                  ),
              ],
            ),
          ),
          Expanded(
            child: debts.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: NoNetwork(message: e is ApiException ? messageFor(e) : '$e', onRetry: () => ref.invalidate(debtsProvider)),
              ),
              data: (d) => ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    color: AppColors.violet,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Row(
                        children: [
                          const Icon(Icons.handshake_outlined, color: AppColors.white, size: 36),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(context.s.totalOwed, style: TextStyle(color: AppColors.white)),
                              Text(formatFcfa(d.totalDue), key: const Key('total-due'), style: titleStyle(size: 26, color: AppColors.white)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (d.rows.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(context.s.nobodyInList, textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                    ),
                  for (final r in d.rows)
                    ListTile(
                      title: Text(r.customer.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BalanceText(r.customer.balance),
                          if (r.since != null) Text(sinceText(r.since), style: const TextStyle(color: AppColors.coralDark, fontSize: 13)),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        await context.push(Routes.customer(r.customer.id));
                        ref.invalidate(debtsProvider);
                      },
                    ),
                  const SizedBox(height: 12),
                  Card(
                    color: AppColors.tint,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Text(context.s.reminderHint, textAlign: TextAlign.center),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _remindSheet(context, ref, d.rows),
                            icon: const Icon(Icons.chat_outlined, color: AppColors.success),
                            label: Text(sendReminderLabel),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
