import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';

class Customer {
  const Customer({
    required this.id,
    required this.name,
    this.phone,
    this.balance = 0,
    this.isNew = false,
  });

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: j['id'] as String,
    name: j['name'] as String,
    phone: j['phone'] as String?,
    balance: (j['balance'] as num?)?.toInt() ?? 0,
  );

  final String id;
  final String name;
  final String? phone;

  /// Ce que le client doit encore (calculé par le serveur).
  final int balance;

  /// Créé pendant la vente : envoyé avec elle.
  final bool isNew;
}

class DebtRow {
  const DebtRow({required this.customer, required this.since});
  final Customer customer;
  final DateTime? since;
}

class SaleBrief {
  const SaleBrief({
    required this.id,
    required this.number,
    required this.status,
    required this.net,
    required this.remaining,
    required this.soldAt,
  });

  factory SaleBrief.fromJson(Map<String, dynamic> j) => SaleBrief(
    id: j['id'] as String,
    number: (j['number'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'PAID',
    net: (j['net'] as num?)?.toInt() ?? 0,
    remaining: (j['remaining'] as num?)?.toInt() ?? 0,
    soldAt: DateTime.tryParse('${j['sold_at']}') ?? DateTime.now(),
  );

  final String id;
  final String number;
  final String status;
  final int net;
  final int remaining;
  final DateTime soldAt;
}

class PaymentBrief {
  const PaymentBrief({required this.amount, required this.method, required this.kind, required this.paidAt});

  factory PaymentBrief.fromJson(Map<String, dynamic> j) => PaymentBrief(
    amount: (j['amount'] as num).toInt(),
    method: (j['method'] as String?) ?? 'cash',
    kind: (j['kind'] as String?) ?? 'payment',
    paidAt: DateTime.tryParse('${j['paid_at']}') ?? DateTime.now(),
  );

  final int amount;
  final String method;
  final String kind;
  final DateTime paidAt;
}

class CustomerCard {
  const CustomerCard({required this.customer, this.since, this.sales = const [], this.payments = const []});
  final Customer customer;
  final DateTime? since;
  final List<SaleBrief> sales;
  final List<PaymentBrief> payments;
}

class CustomersApi {
  CustomersApi(this.api);
  final ApiClient api;

  Future<List<Customer>> search(String q) async {
    final r = await api.get(
      q.isEmpty ? '/customers' : '/customers?search=${Uri.encodeQueryComponent(q)}',
    );
    return [
      for (final c in (r['customers'] as List? ?? const []))
        Customer.fromJson(c as Map<String, dynamic>),
    ];
  }
}

extension CustomersApiMore on CustomersApi {
  Future<Customer> create(Customer c) async => Customer.fromJson(
    (await api.post('/customers', {'id': c.id, 'name': c.name, 'phone': c.phone}))['customer'] as Map<String, dynamic>,
  );

  Future<Customer> update(String id, {required String name, String? phone}) async => Customer.fromJson(
    (await api.put('/customers/$id', {'name': name, 'phone': phone}))['customer'] as Map<String, dynamic>,
  );

  Future<CustomerCard> card(String id) async {
    final r = await api.get('/customers/$id');
    final c = r['customer'] as Map<String, dynamic>;
    return CustomerCard(
      customer: Customer.fromJson(c),
      since: DateTime.tryParse('${c['since']}'),
      sales: [for (final s in (r['sales'] as List? ?? const [])) SaleBrief.fromJson(s as Map<String, dynamic>)],
      payments: [for (final p in (r['payments'] as List? ?? const [])) PaymentBrief.fromJson(p as Map<String, dynamic>)],
    );
  }

  /// filter : all | open | settled
  Future<({int totalDue, List<DebtRow> rows})> debts(String filter) async {
    final r = await api.get('/debts?filter=$filter');
    return (
      totalDue: (r['total_due'] as num?)?.toInt() ?? 0,
      rows: [
        for (final c in (r['customers'] as List? ?? const []))
          DebtRow(
            customer: Customer.fromJson(c as Map<String, dynamic>),
            since: DateTime.tryParse('${c['since']}'),
          ),
      ],
    );
  }
}

/// Texte de la liste des clients.
final customerSearchProvider = NotifierProvider<ValueController<String>, String>(
  () => ValueController<String>(''),
);

final customersProvider = FutureProvider.autoDispose<List<Customer>>(
  (ref) => ref.watch(customersApiProvider).search(ref.watch(customerSearchProvider)),
);

final customerCardProvider = FutureProvider.autoDispose.family<CustomerCard, String>(
  (ref, id) => ref.watch(customersApiProvider).card(id),
);

final debtFilterProvider = NotifierProvider<ValueController<String>, String>(
  () => ValueController<String>('open'),
);

final debtsProvider = FutureProvider.autoDispose<({int totalDue, List<DebtRow> rows})>(
  (ref) => ref.watch(customersApiProvider).debts(ref.watch(debtFilterProvider)),
);

final customersApiProvider = Provider<CustomersApi>(
  (ref) => CustomersApi(ref.watch(apiClientProvider)),
);
