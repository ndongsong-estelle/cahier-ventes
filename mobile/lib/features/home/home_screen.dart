import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/session.dart';
import '../../core/format/dates.dart';
import '../../core/format/fcfa.dart';
import '../../core/router/router.dart';
import '../../core/theme/app_theme.dart';
import '../account/account_flow.dart' show messageFor;
import '../account/ui/widgets.dart';
import '../customers/ui/customer_screen.dart' show statusLabel;
import '../sales/sale_queue.dart';
import '../sales/ui/new_sale_screen.dart' show pendingBanner;
import 'dashboard_api.dart';
import 'subscription_banner.dart';
import 'verify_number.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_common.dart';
import '../../l10n/s_home.dart';
import '../../l10n/s_products.dart';

Map<String, String> get periods => {
  'today': S.current.periodToday,
  'yesterday': S.current.periodYesterday,
  'week': S.current.periodWeek,
  'month': S.current.periodMonth,
  'custom': S.current.periodCustom,
};
String get newSaleAction => S.current.newSale;
String get addProductAction => S.current.addProduct;
String get customersAction => S.current.seeCustomers;

/// Accueil : chiffres de la période, actions rapides, dernières ventes, alertes stock (maquette "Accueil").
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _pick(BuildContext context, WidgetRef ref, String key) async {
    final ctrl = ref.read(dashboardPeriodProvider.notifier);
    if (key != 'custom') {
      ctrl.set(DashboardPeriod(key));
      return;
    }
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: DateTimeRange(start: now.subtract(const Duration(days: 6)), end: now),
    );
    if (range != null) ctrl.set(DashboardPeriod('custom', from: range.start, to: range.end));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final dash = ref.watch(dashboardProvider);
    final period = ref.watch(dashboardPeriodProvider);
    final queue = ref.watch(saleQueueProvider);
    final waiting = queue.where((o) => o.kind == 'sale' && !o.refused).length;
    final refused = queue.where((o) => o.refused).length;
    final storeWide = s.can('dashboard.store');
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: AppColors.white,
              child: Text(
                (s.shopName ?? 'S').characters.first.toUpperCase(),
                style: titleStyle(size: 16, color: AppColors.violet),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(s.shopName ?? context.s.myShop, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(dashboardProvider),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SubscriptionBanner(),
            const VerifyNumberBanner(),
            if (waiting + refused > 0)
              Card(
                color: refused > 0 ? AppColors.tintCoral : AppColors.tint,
                child: ListTile(
                  leading: const Icon(Icons.cloud_upload_outlined, color: AppColors.violet),
                  title: Text(pendingBanner(waiting, refused)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push(Routes.pending),
                ),
              ),
            if (storeWide)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final p in periods.entries)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(p.value),
                          selected: period.key == p.key,
                          onSelected: (_) => _pick(context, ref, p.key),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            dash.when(
              loading: () => const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
              error: (e, _) => NoNetwork(
                message: e is ApiException ? messageFor(e) : '$e',
                onRetry: () => ref.invalidate(dashboardProvider),
              ),
              data: (d) => _Body(d: d, periodLabel: d.mine ? context.s.yourSalesToday : periods[period.key] ?? ''),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.d, required this.periodLabel});
  final Dashboard d;
  final String periodLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    final trend = d.trendPercent;
    Widget tile(IconData icon, String value, String label, {Color color = AppColors.violet, String? sub, VoidCallback? onTap, Key? key}) => Expanded(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Icon(icon, color: color),
                FittedBox(fit: BoxFit.scaleDown, child: Text(value, key: key, style: titleStyle(size: 20))),
                Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                if (sub != null) Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.coralDark)),
              ],
            ),
          ),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: AppColors.violet,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(periodLabel, style: const TextStyle(color: AppColors.white))),
                    if (trend != null)
                      Text(
                        '${trend >= 0 ? '↑ +' : '↓ '}$trend %',
                        key: const Key('trend'),
                        style: TextStyle(color: trend >= 0 ? AppColors.white : AppColors.tintCoral, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(formatFcfa(d.salesNet), key: const Key('sales-net'), style: titleStyle(size: 32, color: AppColors.white)),
                ),
                const SizedBox(height: 8),
                SizedBox(height: 48, width: double.infinity, child: CustomPaint(painter: Sparkline(d.series))),
              ],
            ),
          ),
        ),
        Row(
          children: [
            tile(Icons.shopping_cart_outlined, '${d.salesCount}', context.s.sales, key: const Key('sales-count')),
            tile(Icons.account_balance_wallet_outlined, formatFcfa(d.collected), context.s.collected, color: AppColors.success, key: const Key('collected')),
          ],
        ),
        if (d.customersWithDebt != null)
          Row(
            children: [
              tile(
                Icons.people_outline,
                '${d.customersWithDebt}',
                context.s.customersOnCredit,
                color: AppColors.coralDark,
                sub: (d.debtsRemaining ?? 0) > 0 ? formatFcfa(d.debtsRemaining!) : null,
                onTap: () => context.push(Routes.debts),
                key: const Key('debtors'),
              ),
              tile(Icons.inventory_2_outlined, '${d.productsCount ?? 0}', context.s.tabProducts, onTap: () => context.go(Routes.articles)),
            ],
          ),
        if (d.grossProfit != null)
          Card(
            color: AppColors.tint,
            child: ListTile(
              leading: const Icon(Icons.trending_up, color: AppColors.success),
              title: Text(context.s.estimatedProfit(formatFcfa(d.grossProfit!)), key: const Key('profit')),
              subtitle: Text(context.s.profitCoverage(d.marginCoverage ?? 0)),
            ),
          ),
        const SizedBox(height: 16),
        Text(context.s.quickActions, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        BigButton(label: newSaleAction, icon: Icons.add_shopping_cart, onPressed: () => context.push(Routes.newSale)),
        const SizedBox(height: 8),
        if (s.can('products.create'))
          OutlinedButton.icon(onPressed: () => context.push(Routes.newProduct), icon: const Icon(Icons.add_box_outlined), label: Text(addProductAction)),
        OutlinedButton.icon(onPressed: () => context.go(Routes.customers), icon: const Icon(Icons.people_outline), label: Text(customersAction)),
        const SizedBox(height: 16),
        Text(context.s.latestSales, style: Theme.of(context).textTheme.titleMedium),
        if (d.latest.isEmpty) Text(context.s.noSalesYet, style: TextStyle(color: AppColors.muted)),
        for (final sale in d.latest)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${sale.number}${sale.customer == null ? '' : ' · ${sale.customer}'}'),
            subtitle: Text('${formatTime(sale.soldAt)} · ${statusLabel(sale.status)}'),
            trailing: Text(formatFcfa(sale.net), style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => context.push(Routes.sale(sale.id)),
          ),
        if (d.lowStock.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(context.s.stockAlerts, style: Theme.of(context).textTheme.titleMedium),
          for (final a in d.lowStock)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.warning_amber_rounded, color: AppColors.coralDark),
              title: Text(a.name),
              subtitle: Text(
                context.s.lowStockLine(a.state, a.quantity),
                style: const TextStyle(color: AppColors.coralDark),
              ),
              onTap: () => context.push(Routes.product(a.id)),
            ),
        ],
      ],
    );
  }
}

/// Petite courbe des ventes de la période.
class Sparkline extends CustomPainter {
  Sparkline(this.values);
  final List<int> values;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final max = values.reduce((a, b) => a > b ? a : b);
    if (max <= 0) return;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = size.width * i / (values.length - 1);
      final y = size.height - size.height * values[i] / max;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(Sparkline old) => old.values != values;
}
