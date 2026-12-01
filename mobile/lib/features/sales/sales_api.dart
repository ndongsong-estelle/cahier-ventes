import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';

class SaleLine {
  const SaleLine({required this.name, required this.unitPrice, required this.quantity, required this.total});
  final String name;
  final int unitPrice;
  final int quantity;
  final int total;
}

class SalePayment {
  const SalePayment({required this.amount, required this.method, required this.paidAt});
  final int amount;
  final String method;
  final DateTime paidAt;
}

/// Vente lue depuis l'API (montants et statut calculés par le serveur).
class SaleDetail {
  const SaleDetail({
    required this.id,
    required this.number,
    required this.status,
    required this.gross,
    required this.discount,
    required this.net,
    required this.paid,
    required this.remaining,
    required this.soldAt,
    this.customerName,
    this.customerPhone,
    this.cancelReason,
    this.lines = const [],
    this.payments = const [],
  });

  factory SaleDetail.fromJson(Map<String, dynamic> j) {
    final c = j['customer'] as Map?;
    final cancelled = j['cancelled'] as Map?;
    return SaleDetail(
      id: j['id'] as String,
      number: (j['number'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'PAID',
      gross: (j['gross'] as num?)?.toInt() ?? 0,
      discount: (j['discount'] as num?)?.toInt() ?? 0,
      net: (j['net'] as num?)?.toInt() ?? 0,
      paid: (j['paid'] as num?)?.toInt() ?? 0,
      remaining: (j['remaining'] as num?)?.toInt() ?? 0,
      soldAt: DateTime.tryParse('${j['sold_at']}') ?? DateTime.now(),
      customerName: c?['name'] as String?,
      customerPhone: c?['phone'] as String?,
      cancelReason: cancelled?['reason'] as String?,
      lines: [
        for (final i in (j['items'] as List? ?? const []))
          SaleLine(
            name: (i as Map)['name'] as String,
            unitPrice: (i['unit_price'] as num).toInt(),
            quantity: (i['quantity'] as num).toInt(),
            total: (i['total'] as num).toInt(),
          ),
      ],
      payments: [
        for (final p in (j['payments'] as List? ?? const []))
          SalePayment(
            amount: ((p as Map)['amount'] as num).toInt(),
            method: (p['method'] as String?) ?? 'cash',
            paidAt: DateTime.tryParse('${p['paid_at']}') ?? DateTime.now(),
          ),
      ],
    );
  }

  final String id;
  final String number;
  final String status;
  final int gross;
  final int discount;
  final int net;
  final int paid;
  final int remaining;
  final DateTime soldAt;
  final String? customerName;
  final String? customerPhone;
  final String? cancelReason;
  final List<SaleLine> lines;
  final List<SalePayment> payments;

  bool get cancelled => status == 'CANCELLED';
}

class SalesApi {
  SalesApi(this.api);
  final ApiClient api;

  Future<SaleDetail> get(String id) async =>
      SaleDetail.fromJson((await api.get('/sales/$id'))['sale'] as Map<String, dynamic>);

  Future<List<SaleDetail>> list({DateTime? from, DateTime? to}) async {
    final q = [
      if (from != null) 'from=${Uri.encodeQueryComponent(from.toUtc().toIso8601String())}',
      if (to != null) 'to=${Uri.encodeQueryComponent(to.toUtc().toIso8601String())}',
    ].join('&');
    final r = await api.get(q.isEmpty ? '/sales' : '/sales?$q');
    return [for (final s in (r['sales'] as List? ?? const [])) SaleDetail.fromJson(s as Map<String, dynamic>)];
  }

  Future<Uint8List> receipt(String id) async =>
      Uint8List.fromList(await api.getBytes('/invoices/$id/pdf'));

  Future<SaleDetail> cancel(String id, String reason) async => SaleDetail.fromJson(
    (await api.post('/sales/$id/cancel', {'reason': reason}))['sale'] as Map<String, dynamic>,
  );
}

final salesApiProvider = Provider<SalesApi>((ref) => SalesApi(ref.watch(apiClientProvider)));

final saleDetailProvider = FutureProvider.autoDispose.family<SaleDetail, String>(
  (ref, id) => ref.watch(salesApiProvider).get(id),
);
