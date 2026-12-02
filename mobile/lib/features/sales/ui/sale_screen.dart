import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/format/dates.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../../customers/ui/customer_screen.dart' show statusLabel;
import '../receipt.dart';
import '../sale_queue.dart';
import '../sales_api.dart';
import 'checkout_screen.dart' show methods;
import '../../../l10n/strings.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_products.dart';
import '../../../l10n/s_sales.dart';

String get shareReceiptLabel => S.current.shareReceipt;
String get cancelSaleLabel => S.current.cancelSale;
String get salePaymentLabel => S.current.recordPayment;

/// Détail d'une vente : lignes, remise, total, payé, reste, paiements ; reçu, paiement, annulation.
class SaleScreen extends ConsumerWidget {
  const SaleScreen({super.key, required this.saleId});
  final String saleId;

  Future<void> _pay(BuildContext context, WidgetRef ref, SaleDetail sale) async {
    final r = await showDialog<(int, String)>(
      context: context,
      builder: (_) => _PaymentDialog(remaining: sale.remaining),
    );
    if (r == null) return;
    final id = const Uuid().v4();
    final result = await ref.read(saleQueueProvider.notifier).sendNow(
      PendingOp(
        id: id,
        kind: 'payment',
        path: '/sales/${sale.id}/payments',
        body: {'id': id, 'amount': r.$1, 'method': r.$2},
        label: S.current.paymentOp(sale.number, formatFcfa(r.$1)),
        createdAt: DateTime.now(),
      ),
    );
    if (!context.mounted) return;
    final text = switch (result) {
      Sent() => S.current.paymentRecorded,
      Queued() => S.current.paymentQueued,
      Refused(:final error) => error.message ?? S.current.paymentRefused,
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    ref.invalidate(saleDetailProvider(saleId));
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref, SaleDetail sale) async {
    final reason = await showDialog<String>(context: context, builder: (_) => const _CancelDialog());
    if (reason == null) return;
    try {
      await ref.read(salesApiProvider).cancel(sale.id, reason);
      ref.invalidate(saleDetailProvider(saleId));
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(messageFor(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sale = ref.watch(saleDetailProvider(saleId));
    final s = ref.watch(sessionProvider);
    return Scaffold(
      appBar: AppBar(title: Text(sale.value?.number ?? context.s.sale)),
      body: sale.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(message: e is ApiException ? messageFor(e) : '$e', onRetry: () => ref.invalidate(saleDetailProvider(saleId))),
        ),
        data: (d) {
          Widget row(String label, String value, {Color? color, bool strong = false}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                Expanded(child: Text(label, style: TextStyle(color: strong ? AppColors.navy : AppColors.muted, fontWeight: strong ? FontWeight.w600 : null))),
                Text(value, style: TextStyle(color: color ?? AppColors.text, fontWeight: FontWeight.w600, fontSize: strong ? 20 : 16)),
              ],
            ),
          );
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(formatDay(d.soldAt), style: const TextStyle(color: AppColors.muted)),
              Text(
                statusLabel(d.status),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: switch (d.status) {
                    'PAID' => AppColors.success,
                    'CANCELLED' => AppColors.muted,
                    _ => AppColors.coralDark,
                  },
                ),
              ),
              if (d.cancelReason != null) Text(context.s.reasonLine(d.cancelReason!)),
              if (d.customerName != null) ...[
                const SizedBox(height: 8),
                Text(context.s.customerLine(d.customerName, d.customerPhone)),
              ],
              const SizedBox(height: 12),
              for (final l in d.lines)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.name),
                  subtitle: Text('${l.quantity} × ${formatFcfa(l.unitPrice)}'),
                  trailing: Text(formatFcfa(l.total), style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              const Divider(),
              row(context.s.subtotal, formatFcfa(d.gross)),
              if (d.discount > 0) row(context.s.discount, '- ${formatFcfa(d.discount)}', color: AppColors.success),
              row(context.s.total, formatFcfa(d.net), strong: true),
              row(context.s.paid, formatFcfa(d.paid), color: AppColors.success),
              row(context.s.remaining, formatFcfa(d.remaining), color: d.remaining > 0 ? AppColors.coralDark : null),
              if (d.payments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(context.s.payments, style: Theme.of(context).textTheme.titleMedium),
                for (final p in d.payments)
                  Text(
                    '${formatTime(p.paidAt)} · ${p.amount < 0 ? context.s.refundPrefix : ''}${formatFcfa(p.amount.abs())} · ${methods[p.method] ?? p.method}',
                    style: const TextStyle(color: AppColors.muted),
                  ),
              ],
              const SizedBox(height: 20),
              BigButton(
                label: shareReceiptLabel,
                icon: Icons.share_outlined,
                onPressed: () => shareReceipt(context, ref, d.id, d.number),
              ),
              if (d.remaining > 0 && s.can('payments.create')) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _pay(context, ref, d),
                  icon: const Icon(Icons.payments_outlined),
                  label: Text(salePaymentLabel),
                ),
              ],
              if (!d.cancelled && s.can('sales.cancel')) ...[
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppColors.coralDark),
                  onPressed: () => _cancel(context, ref, d),
                  icon: const Icon(Icons.undo),
                  label: Text(cancelSaleLabel),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.remaining});
  final int remaining;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final _amount = TextEditingController(text: '${widget.remaining}');
  String _method = 'cash';
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(salePaymentLabel),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _amount, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.s.amountReceived, suffixText: 'FCFA')),
          Wrap(
            spacing: 6,
            children: [
              for (final m in methods.entries)
                ChoiceChip(label: Text(m.value), selected: _method == m.key, onSelected: (_) => setState(() => _method = m.key)),
            ],
          ),
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.s.close)),
      FilledButton(
        onPressed: () {
          final a = parseFcfa(_amount.text) ?? 0;
          if (a <= 0 || a > widget.remaining) {
            setState(() => _error = context.s.betweenOneAnd(formatFcfa(widget.remaining)));
            return;
          }
          Navigator.pop(context, (a, _method));
        },
        child: Text(context.s.save),
      ),
    ],
  );
}

class _CancelDialog extends StatefulWidget {
  const _CancelDialog();

  @override
  State<_CancelDialog> createState() => _CancelDialogState();
}

class _CancelDialogState extends State<_CancelDialog> {
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.s.cancelSaleQuestion),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(context.s.cancelSaleExplain),
        const SizedBox(height: 12),
        TextField(controller: _reason, decoration: InputDecoration(labelText: context.s.reason)),
        if (_error != null) Notice(_error!),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.s.keepSale)),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.coralDark),
        onPressed: () {
          if (_reason.text.trim().length < 2) {
            setState(() => _error = context.s.enterReason);
            return;
          }
          Navigator.pop(context, _reason.text.trim());
        },
        child: Text(context.s.cancelSale),
      ),
    ],
  );
}
