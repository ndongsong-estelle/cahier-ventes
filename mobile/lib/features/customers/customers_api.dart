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

final customersApiProvider = Provider<CustomersApi>(
  (ref) => CustomersApi(ref.watch(apiClientProvider)),
);
