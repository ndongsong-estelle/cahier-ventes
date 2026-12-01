import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

class LatestSale {
  const LatestSale({required this.id, required this.number, required this.net, required this.status, this.customer, required this.soldAt});
  final String id;
  final String number;
  final int net;
  final String status;
  final String? customer;
  final DateTime soldAt;
}

class StockAlert {
  const StockAlert({required this.id, required this.name, required this.quantity, required this.state});
  final String id;
  final String name;
  final int? quantity;
  final String state;
}

/// Réponse de GET /dashboard (définitions exactes côté serveur).
class Dashboard {
  const Dashboard({
    required this.period,
    required this.salesNet,
    required this.salesCount,
    required this.collected,
    this.trendPercent,
    this.series = const [],
    this.latest = const [],
    this.debtsRemaining,
    this.customersWithDebt,
    this.productsCount,
    this.lowStock = const [],
    this.mine = false,
    this.grossProfit,
    this.marginCoverage,
  });

  factory Dashboard.fromJson(Map<String, dynamic> j) => Dashboard(
    period: (j['period'] as String?) ?? 'today',
    salesNet: (j['sales_net'] as num?)?.toInt() ?? 0,
    salesCount: (j['sales_count'] as num?)?.toInt() ?? 0,
    collected: (j['collected'] as num?)?.toInt() ?? 0,
    trendPercent: (j['trend_percent'] as num?)?.toInt(),
    series: [for (final v in (j['series'] as List? ?? const [])) (v as num).toInt()],
    latest: [
      for (final s in (j['latest_sales'] as List? ?? const []))
        LatestSale(
          id: (s as Map)['id'] as String,
          number: (s['number'] as String?) ?? '',
          net: (s['net'] as num?)?.toInt() ?? 0,
          status: (s['status'] as String?) ?? 'PAID',
          customer: s['customer'] as String?,
          soldAt: DateTime.tryParse('${s['sold_at']}') ?? DateTime.now(),
        ),
    ],
    debtsRemaining: (j['debts_remaining'] as num?)?.toInt(),
    customersWithDebt: (j['customers_with_debt'] as num?)?.toInt(),
    productsCount: (j['products_count'] as num?)?.toInt(),
    lowStock: [
      for (final p in (j['low_stock'] as List? ?? const []))
        StockAlert(
          id: (p as Map)['id'] as String,
          name: p['name'] as String,
          quantity: (p['stock_quantity'] as num?)?.toInt(),
          state: (p['stock_state'] as String?) ?? 'out',
        ),
    ],
    mine: j['scope'] == 'mine',
    grossProfit: (j['gross_profit'] as num?)?.toInt(),
    marginCoverage: (j['margin_coverage_percent'] as num?)?.toInt(),
  );

  final String period;
  final int salesNet;
  final int salesCount;
  final int collected;
  final int? trendPercent;
  final List<int> series;
  final List<LatestSale> latest;
  final int? debtsRemaining;
  final int? customersWithDebt;
  final int? productsCount;
  final List<StockAlert> lowStock;

  /// Vendeur : ses propres ventes du jour seulement.
  final bool mine;

  /// Propriétaire seulement : bénéfice brut estimé et part des ventes couverte par un prix d'achat.
  final int? grossProfit;
  final int? marginCoverage;
}

/// Période choisie : today | yesterday | week | month | custom (+ dates).
class DashboardPeriod {
  const DashboardPeriod(this.key, {this.from, this.to});
  final String key;
  final DateTime? from;
  final DateTime? to;

  String get query {
    if (key != 'custom' || from == null || to == null) return 'period=$key';
    String d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    return 'period=custom&from=${d(from!)}&to=${d(to!)}';
  }
}

final dashboardPeriodProvider = NotifierProvider<ValueController<DashboardPeriod>, DashboardPeriod>(
  () => ValueController<DashboardPeriod>(const DashboardPeriod('today')),
);

final dashboardProvider = FutureProvider.autoDispose<Dashboard>((ref) async {
  final api = ref.watch(apiClientProvider);
  final p = ref.watch(dashboardPeriodProvider);
  return Dashboard.fromJson(await api.get('/dashboard?${p.query}'));
});
