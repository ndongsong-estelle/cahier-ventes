import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show normalizePhone;
import '../../account/ui/widgets.dart';
import '../../customers/customers_api.dart';
import '../cart.dart';
import '../receipt.dart';
import '../sale_queue.dart';

const methods = {
  'cash': 'Espèces',
  'orange_money': 'Orange Money',
  'mtn_momo': 'MTN Mobile Money',
  'transfer': 'Virement',
  'other': 'Autre',
};

const chooseCustomerLabel = 'Choisir le client';
const confirmLabel = 'Encaisser';
const queuedText = 'Pas de réseau : la vente est gardée et sera envoyée dès que possible.';

/// Encaisser : montant reçu, moyen, client (obligatoire s'il reste à payer).
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  late final _received = TextEditingController(text: '${ref.read(cartProvider).net}');
  String _method = 'cash';
  Customer? _customer;
  bool _busy = false;
  String? _error;

  // Une seule clé par vente : un nouvel essai après une coupure renvoie la même vente.
  final _saleId = const Uuid().v4();
  final _paymentId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _received.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _received.dispose();
    super.dispose();
  }

  int get _amount => parseFcfa(_received.text) ?? 0;

  Future<void> _pickCustomer() async {
    final c = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CustomerPicker(),
    );
    if (c != null) setState(() => _customer = c);
  }

  Future<void> _submit() async {
    final cart = ref.read(cartProvider);
    final remaining = cart.net - _amount.clamp(0, cart.net);
    if (remaining > 0 && _customer == null) {
      setState(() => _error = 'Choisissez le client : il reste ${formatFcfa(remaining)} à payer.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final c = _customer;
    final body = <String, dynamic>{
      'id': _saleId,
      'items': [
        // Nom et prix servent seulement à réafficher une vente refusée : le serveur recalcule tout.
        for (final l in cart.lines)
          {'product_id': l.product.id, 'quantity': l.quantity, 'name': l.product.name, 'unit_price': l.product.sellingPrice},
      ],
      if (cart.discount > 0) 'discount': {'type': cart.discountType, 'value': cart.discountValue},
      if (_amount > 0) 'payment': {'id': _paymentId, 'amount': _amount, 'method': _method},
      if (c != null && c.isNew) 'customer': {'id': c.id, 'name': c.name, 'phone': c.phone},
      if (c != null && !c.isNew) 'customer_id': c.id,
      'sold_at': DateTime.now().toUtc().toIso8601String(),
    };
    final result = await ref.read(saleQueueProvider.notifier).sendNow(
      PendingOp(
        id: _saleId,
        kind: 'sale',
        path: '/sales',
        body: body,
        label: 'Vente de ${formatFcfa(cart.net)}${c == null ? '' : ' à ${c.name}'}',
        createdAt: DateTime.now(),
      ),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case Refused(:final error):
        // Rien n'est enregistré : le panier reste pour corriger.
        setState(() => _error = refusalText(error));
      case Sent(:final response):
        ref.read(cartProvider.notifier).clear();
        final sale = response['sale'] as Map<String, dynamic>? ?? const {};
        await _done(
          title: 'Vente enregistrée',
          number: sale['number'] as String?,
          change: (response['change'] as num?)?.toInt() ?? 0,
          saleId: sale['id'] as String?,
        );
      case Queued():
        ref.read(cartProvider.notifier).clear();
        await _done(title: 'Vente gardée', message: queuedText);
    }
  }

  Future<void> _done({
    required String title,
    String? number,
    int change = 0,
    String? message,
    String? saleId,
  }) async {
    final next = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: Icon(message == null ? Icons.check_circle : Icons.cloud_off, color: message == null ? AppColors.success : AppColors.violet, size: 48),
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (number != null) Text('Reçu $number', style: const TextStyle(fontSize: 18)),
            if (change > 0) ...[
              const SizedBox(height: 8),
              Text('Monnaie à rendre : ${formatFcfa(change)}', style: titleStyle(size: 20, color: AppColors.success)),
            ],
            if (message != null) Text(message, textAlign: TextAlign.center),
          ],
        ),
        actions: [
          if (saleId != null && number != null) ...[
            TextButton.icon(
              onPressed: () => shareReceipt(context, ref, saleId, number),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Partager le reçu'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, 'detail'),
              child: const Text('Voir la vente'),
            ),
          ],
          FilledButton(
            onPressed: () => Navigator.pop(context, 'new'),
            child: const Text('Nouvelle vente'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    context.go(Routes.newSale);
    if (next == 'detail' && saleId != null) context.push(Routes.sale(saleId));
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final amount = _amount;
    final remaining = cart.net - amount.clamp(0, cart.net);
    final change = amount - cart.net;
    return Scaffold(
      appBar: AppBar(title: const Text('Encaisser')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Total à payer', style: Theme.of(context).textTheme.bodySmall),
          Text(formatFcfa(cart.net), style: titleStyle(size: 36, color: AppColors.violet)),
          const SizedBox(height: 16),
          TextField(
            key: const Key('received'),
            controller: _received,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 22),
            decoration: const InputDecoration(labelText: 'Montant reçu', suffixText: 'FCFA'),
          ),
          Wrap(
            spacing: 8,
            children: [
              ActionChip(label: const Text('Tout'), onPressed: () => _received.text = '${cart.net}'),
              ActionChip(label: const Text('Rien pour l’instant'), onPressed: () => _received.text = '0'),
            ],
          ),
          const SizedBox(height: 8),
          if (change > 0)
            Text('Monnaie à rendre : ${formatFcfa(change)}', style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w600))
          else if (remaining > 0)
            Text('Reste à payer : ${formatFcfa(remaining)}', style: const TextStyle(color: AppColors.coralDark, fontWeight: FontWeight.w600)),
          const SizedBox(height: 16),
          Text('Moyen de paiement', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in methods.entries)
                ChoiceChip(label: Text(m.value), selected: _method == m.key, onSelected: (_) => setState(() => _method = m.key)),
            ],
          ),
          const SizedBox(height: 16),
          Text(remaining > 0 ? 'Client (obligatoire)' : 'Client (facultatif)', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          if (_customer == null)
            OutlinedButton.icon(onPressed: _pickCustomer, icon: const Icon(Icons.person_add_alt), label: const Text(chooseCustomerLabel))
          else
            Card(
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text(_customer!.name),
                subtitle: _customer!.phone == null ? null : Text(_customer!.phone!),
                trailing: IconButton(tooltip: 'Retirer le client', icon: const Icon(Icons.close), onPressed: () => setState(() => _customer = null)),
              ),
            ),
          if (_error != null) Notice(_error!),
          const SizedBox(height: 20),
          BigButton(label: confirmLabel, icon: Icons.check, busy: _busy, onPressed: cart.isEmpty ? null : _submit),
        ],
      ),
    );
  }
}

/// Message clair pour un refus du serveur.
String refusalText(ApiException e) => switch (e.code) {
  'stock_insufficient' => e.message ?? 'Le stock ne suffit pas.',
  'customer_required' => 'Choisissez le client : la vente n’est pas entièrement payée.',
  'unknown_product' => 'Un article de la vente n’existe plus. Retirez-le du panier.',
  'discount_too_big' => 'La remise dépasse le total.',
  'subscription_expired' => 'Votre abonnement a expiré : les nouvelles ventes sont bloquées. Contactez Ladons.',
  _ => e.message ?? 'La vente a été refusée.',
};

/// Choisir un client existant ou en créer un (nom, téléphone).
class CustomerPicker extends ConsumerStatefulWidget {
  const CustomerPicker({super.key});

  @override
  ConsumerState<CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends ConsumerState<CustomerPicker> {
  final _search = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  List<Customer> _found = const [];
  bool _creating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(''));
  }

  @override
  void dispose() {
    _search.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load(String q) async {
    try {
      final list = await ref.read(customersApiProvider).search(q);
      if (mounted) setState(() => _found = list);
    } on ApiException {
      // Hors ligne : on peut toujours créer le client avec la vente.
      if (mounted) setState(() => _found = const []);
    }
  }

  void _createCustomer() {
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
    Navigator.pop(context, Customer(id: const Uuid().v4(), name: _name.text.trim(), phone: phone, isNew: true));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: 20, right: 20, top: 16, bottom: MediaQuery.viewInsetsOf(context).bottom + 16),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _creating
            ? [
                Text('Nouveau client', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Nom du client *')),
                const SizedBox(height: 12),
                TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Téléphone', prefixText: '+237 ')),
                if (_error != null) Notice(_error!),
                const SizedBox(height: 12),
                BigButton(label: 'Ajouter ce client', onPressed: _createCustomer),
              ]
            : [
                TextField(
                  controller: _search,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Rechercher un client…'),
                  onChanged: (v) => _load(v.trim()),
                ),
                for (final c in _found.take(8))
                  ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text(c.name),
                    subtitle: c.phone == null ? null : Text(c.phone!),
                    onTap: () => Navigator.pop(context, c),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _creating = true;
                    _name.text = _search.text.trim();
                  }),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('Nouveau client'),
                ),
              ],
      ),
    ),
  );
}
