import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/contact.dart';
import '../../account/account_flow.dart' show normalizePhone;
import '../../account/ui/widgets.dart';
import '../../sales/sale_queue.dart';
import '../../sales/ui/checkout_screen.dart' show methods;
import '../customers_api.dart';

/// "Depuis 5 jours", "Depuis 1 semaine", "Depuis aujourd'hui".
String sinceText(DateTime? since, {DateTime? now}) {
  if (since == null) return '';
  final days = (now ?? DateTime.now()).difference(since).inDays;
  if (days <= 0) return "Depuis aujourd'hui";
  if (days == 1) return 'Depuis hier';
  if (days < 7) return 'Depuis $days jours';
  final weeks = days ~/ 7;
  if (days < 30) return weeks == 1 ? 'Depuis 1 semaine' : 'Depuis $weeks semaines';
  final months = days ~/ 30;
  return 'Depuis $months mois';
}

/// "Doit : 12 000 FCFA" en coral, ou "Aucun dû" en vert.
class BalanceText extends StatelessWidget {
  const BalanceText(this.balance, {super.key, this.size = 15});
  final int balance;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    balance > 0 ? 'Doit : ${formatFcfa(balance)}' : 'Aucun dû',
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w600,
      color: balance > 0 ? AppColors.coralDark : AppColors.success,
    ),
  );
}

Future<void> sendReminder(WidgetRef ref, Customer c, int amount) async {
  final phone = c.phone;
  if (phone == null) return;
  final shop = ref.read(sessionProvider).shopName ?? '';
  await ref.read(urlOpenerProvider)(
    whatsAppUri(phone, reminderText(name: c.name, shop: shop, amount: amount)),
  );
}

Future<void> callCustomer(WidgetRef ref, Customer c) async {
  final phone = c.phone;
  if (phone != null) await ref.read(urlOpenerProvider)(callUri(phone));
}

/// Nouveau client ou modification : nom, téléphone.
class CustomerDialog extends ConsumerStatefulWidget {
  const CustomerDialog({super.key, this.customer});
  final Customer? customer;

  @override
  ConsumerState<CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends ConsumerState<CustomerDialog> {
  late final _name = TextEditingController(text: widget.customer?.name);
  late final _phone = TextEditingController(text: (widget.customer?.phone ?? '').replaceFirst('+237', ''));
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final phoneText = _phone.text.trim();
    final phone = phoneText.isEmpty ? null : normalizePhone(phoneText);
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Écrivez le nom du client.');
      return;
    }
    if (phoneText.isNotEmpty && phone == null) {
      setState(() => _error = 'Ce numéro ne semble pas correct.');
      return;
    }
    setState(() => _busy = true);
    final api = ref.read(customersApiProvider);
    try {
      final c = widget.customer;
      final saved = c == null
          ? await api.create(Customer(id: const Uuid().v4(), name: _name.text.trim(), phone: phone))
          : await api.update(c.id, name: _name.text.trim(), phone: phone);
      if (mounted) Navigator.pop(context, saved);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.isNetwork ? 'Il faut du réseau pour enregistrer le client.' : (e.message ?? 'Réessayez.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.customer == null ? 'Nouveau client' : 'Modifier le client'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nom du client *')),
          const SizedBox(height: 12),
          TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone', prefixText: '+237 ')),
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
      FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
    ],
  );
}

/// Paiement d'une dette : montant (prérempli avec le solde) et moyen. Passe par la file d'envoi.
class DebtPaymentDialog extends ConsumerStatefulWidget {
  const DebtPaymentDialog({super.key, required this.customer, required this.balance});
  final Customer customer;
  final int balance;

  @override
  ConsumerState<DebtPaymentDialog> createState() => _DebtPaymentDialogState();
}

class _DebtPaymentDialogState extends ConsumerState<DebtPaymentDialog> {
  late final _amount = TextEditingController(text: '${widget.balance}');
  String _method = 'cash';
  final _id = const Uuid().v4();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = parseFcfa(_amount.text) ?? 0;
    if (amount <= 0) {
      setState(() => _error = 'Indiquez le montant reçu.');
      return;
    }
    if (amount > widget.balance) {
      setState(() => _error = '${widget.customer.name} ne doit que ${formatFcfa(widget.balance)}.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final r = await ref.read(saleQueueProvider.notifier).sendNow(
      PendingOp(
        id: _id,
        kind: 'payment',
        path: '/customers/${widget.customer.id}/payments',
        body: {'id': _id, 'amount': amount, 'method': _method},
        label: 'Paiement de ${widget.customer.name} : ${formatFcfa(amount)}',
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (r) {
      case Refused(:final error):
        setState(() => _error = error.message ?? 'Paiement refusé.');
      case Sent():
        Navigator.pop(context, 'sent');
      case Queued():
        Navigator.pop(context, 'queued');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Enregistrer un paiement'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${widget.customer.name} doit ${formatFcfa(widget.balance)}.'),
          const SizedBox(height: 12),
          TextField(
            key: const Key('debt-amount'),
            controller: _amount,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Montant reçu', suffixText: 'FCFA'),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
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
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
      FilledButton(onPressed: _busy ? null : _save, child: const Text('Enregistrer')),
    ],
  );
}
