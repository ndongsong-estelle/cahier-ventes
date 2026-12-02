import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../../sales/ui/checkout_screen.dart' show methods;
import '../../sales/sale_queue.dart';
import '../customers_api.dart';
import 'common.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_customers.dart';
import '../../../l10n/s_sales.dart';

String get payDebtLabel => S.current.recordPayment;
String get remindLabel => S.current.whatsappReminder;
String get callLabel => S.current.call;
String get pendingPaymentText => S.current.paymentWaiting;

String statusLabel(String s) => switch (s) {
  'PAID' => S.current.statusPaid,
  'PARTIALLY_PAID' => S.current.statusPartlyPaid,
  'UNPAID' => S.current.statusUnpaid,
  'CANCELLED' => S.current.statusCancelled,
  _ => s,
};

/// Fiche client : coordonnées, solde, paiement, rappel WhatsApp, appel, historique.
class CustomerScreen extends ConsumerWidget {
  const CustomerScreen({super.key, required this.customerId});
  final String customerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = ref.watch(customerCardProvider(customerId));
    final s = ref.watch(sessionProvider);
    final waiting = ref
        .watch(saleQueueProvider)
        .where((o) => o.path == '/customers/$customerId/payments' && !o.refused)
        .length;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.s.customer),
        actions: [
          if (s.can('customers.update') && card.hasValue)
            IconButton(
              tooltip: context.s.edit,
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final c = await showDialog<Customer>(
                  context: context,
                  builder: (_) => CustomerDialog(customer: card.value!.customer),
                );
                if (c != null) ref.invalidate(customerCardProvider(customerId));
              },
            ),
        ],
      ),
      body: Column(
        children: [
          if (waiting > 0)
            Material(
              color: AppColors.tint,
              child: ListTile(
                leading: const Icon(Icons.cloud_upload_outlined, color: AppColors.violet),
                title: Text(waiting == 1 ? pendingPaymentText : context.s.paymentsWaiting(waiting)),
              ),
            ),
          Expanded(child: card.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(message: e is ApiException ? messageFor(e) : '$e', onRetry: () => ref.invalidate(customerCardProvider(customerId))),
        ),
        data: (d) {
          final c = d.customer;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(c.name, style: titleStyle(size: 24)),
              if (c.phone != null) Text(c.phone!, style: const TextStyle(color: AppColors.muted)),
              const SizedBox(height: 12),
              Card(
                color: c.balance > 0 ? AppColors.tintCoral : AppColors.tint,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BalanceText(c.balance, size: 22),
                      if (c.balance > 0 && d.since != null)
                        Text(sinceText(d.since), style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              if (c.balance > 0 && s.can('payments.create'))
                BigButton(
                  label: payDebtLabel,
                  icon: Icons.payments_outlined,
                  onPressed: () async {
                    final r = await showDialog<String>(
                      context: context,
                      builder: (_) => DebtPaymentDialog(customer: c, balance: c.balance),
                    );
                    if (r == null || !context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          r == 'sent' ? context.s.paymentRecorded : context.s.paymentQueued,
                        ),
                      ),
                    );
                    ref.invalidate(customerCardProvider(customerId));
                  },
                ),
              if (c.phone != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (c.balance > 0) ...[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => sendReminder(ref, c, c.balance),
                          icon: const Icon(Icons.chat_outlined),
                          label: Text(remindLabel),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => callCustomer(ref, c),
                        icon: const Icon(Icons.call_outlined),
                        label: Text(callLabel),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 20),
              Text(context.s.purchases, style: Theme.of(context).textTheme.titleMedium),
              if (d.sales.isEmpty) Text(context.s.noPurchases, style: TextStyle(color: AppColors.muted)),
              for (final sale in d.sales)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: () async {
                    await context.push(Routes.sale(sale.id));
                    ref.invalidate(customerCardProvider(customerId));
                  },
                  title: Text('${sale.number} · ${formatFcfa(sale.net)}'),
                  subtitle: Text('${formatDate(sale.soldAt)} · ${statusLabel(sale.status)}'),
                  trailing: sale.remaining > 0
                      ? Text(formatFcfa(sale.remaining), style: const TextStyle(color: AppColors.coralDark, fontWeight: FontWeight.w600))
                      : null,
                ),
              const SizedBox(height: 12),
              Text(context.s.payments, style: Theme.of(context).textTheme.titleMedium),
              if (d.payments.isEmpty) Text(context.s.noPayments, style: TextStyle(color: AppColors.muted)),
              for (final p in d.payments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    p.amount < 0 ? context.s.refundLine(formatFcfa(-p.amount)) : formatFcfa(p.amount),
                    style: TextStyle(color: p.amount < 0 ? AppColors.coralDark : AppColors.success, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${formatDate(p.paidAt)} · ${methods[p.method] ?? p.method}'),
                ),
            ],
          );
        },
      )),
        ],
      ),
    );
  }
}
