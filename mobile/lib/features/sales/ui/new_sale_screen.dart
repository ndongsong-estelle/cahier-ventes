import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/providers.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/ui/widgets.dart';
import '../../products/product.dart';
import '../../products/products_api.dart';
import '../../products/ui/product_picture.dart';
import '../../home/verify_number.dart';
import '../cart.dart';
import '../sale_queue.dart';
import '../../home/subscription_banner.dart';
import 'quick_product_sheet.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_products.dart';
import '../../../l10n/s_sales.dart';

String get createProductLabel => S.current.createNewProduct;
String get checkoutLabel => S.current.checkout;

/// Résultats de recherche pour la vente (matches d'abord : anti-doublon).
final saleSearchProvider = NotifierProvider<ValueController<String>, String>(
  () => ValueController<String>(''),
);

final saleResultsProvider = FutureProvider.autoDispose<List<Product>>((ref) async {
  final q = ref.watch(saleSearchProvider);
  if (q.isEmpty) return const [];
  return (await ref.watch(productsApiProvider).list(search: q)).items;
});

/// Nouvelle vente : recherche, panier (+/−), remise, total, "Encaisser" (maquette "Nouvelle vente").
class NewSaleScreen extends ConsumerStatefulWidget {
  const NewSaleScreen({super.key});

  @override
  ConsumerState<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends ConsumerState<NewSaleScreen> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Ce qui attendait (réseau revenu) part à l'ouverture de l'écran.
    Future.microtask(() => ref.read(saleQueueProvider.notifier).flush());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery(String v) => ref.read(saleSearchProvider.notifier).set(v.trim());

  void _add(Product p) {
    final ok = ref.read(cartProvider.notifier).add(p);
    if (ok) {
      _search.clear();
      _setQuery('');
      return;
    }
    final canFix = ref.read(sessionProvider).can('stock.adjust');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          context.s.notEnough(p.isOut, p.name, p.stockQuantity),
        ),
        action: canFix
            ? SnackBarAction(
                label: context.s.fixStock,
                onPressed: () => context.push(Routes.product(p.id)),
              )
            : null,
      ),
    );
  }

  Future<void> _create() async {
    final p = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      builder: (_) => QuickProductSheet(initialName: _search.text.trim()),
    );
    if (p == null) return; // Fermé sans enregistrer : le panier reste tel quel.
    ref.read(cartProvider.notifier).add(p);
    _search.clear();
    _setQuery('');
  }

  Future<void> _discount() async {
    final cart = ref.read(cartProvider);
    final r = await showDialog<(String, int)>(
      context: context,
      builder: (_) => DiscountDialog(type: cart.discountType, value: cart.discountValue),
    );
    if (r != null) ref.read(cartProvider.notifier).setDiscount(r.$1, r.$2);
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final query = ref.watch(saleSearchProvider);
    final pending = ref.watch(saleQueueProvider);
    final waiting = pending.where((o) => o.kind == 'sale' && !o.refused).length;
    final refused = pending.where((o) => o.refused).length;
    if (ref.watch(sessionProvider.select((s) => s.phoneCheck.blocked))) {
      return Scaffold(
        appBar: AppBar(title: Text(context.s.newSale)),
        body: const VerifyNumberBlockedPanel(),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(context.s.newSale)),
      body: Column(
        children: [
          if (waiting + refused > 0)
            Material(
              color: refused > 0 ? AppColors.tintCoral : AppColors.tint,
              child: ListTile(
                dense: true,
                leading: Icon(
                  refused > 0 ? Icons.error_outline : Icons.cloud_upload_outlined,
                  color: refused > 0 ? AppColors.coralDark : AppColors.violet,
                ),
                title: Text(pendingBanner(waiting, refused)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.pending),
              ),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: SubscriptionBanner(),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              key: const Key('sale-search'),
              controller: _search,
              decoration: InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: context.s.searchProduct,
              ),
              onChanged: _setQuery,
            ),
          ),
          Expanded(
            child: query.isEmpty ? _CartList(cart: cart, onAdd: _add, onCreate: _create) : _Results(onAdd: _add, onCreate: _create),
          ),
          _Summary(cart: cart, onDiscount: _discount),
        ],
      ),
    );
  }
}

String pendingBanner(int waiting, int refused) {
  final parts = <String>[
    if (waiting > 0) S.current.pendingSales(waiting),
    if (refused > 0) S.current.refusedOps(refused),
  ];
  return parts.join(' · ');
}

class _Results extends ConsumerWidget {
  const _Results({required this.onAdd, required this.onCreate});
  final void Function(Product) onAdd;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(saleResultsProvider);
    final create = ListTile(
      leading: const Icon(Icons.add_circle_outline, color: AppColors.violet),
      title: Text(createProductLabel, style: TextStyle(color: AppColors.violet, fontWeight: FontWeight.w600)),
      onTap: onCreate,
    );
    return results.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => ListView(children: [create]),
      data: (items) => ListView(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final p in items) _ProductRow(product: p, onAdd: () => onAdd(p)),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.all(16),
              child: Text(context.s.noProductMatch, style: TextStyle(color: AppColors.muted)),
            ),
          create,
        ],
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.onAdd});
  final Product product;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: ClipRRect(
      borderRadius: BorderRadius.circular(AppSizes.controlRadius),
      child: ProductPicture(name: product.name, url: product.photoUrl, size: 48),
    ),
    title: Text(product.name),
    subtitle: Text(
      '${formatFcfa(product.sellingPrice)} · ${stockText(product)}',
      style: TextStyle(color: product.isOut ? AppColors.coralDark : AppColors.muted),
    ),
    trailing: IconButton(
      tooltip: context.s.add,
      icon: const Icon(Icons.add_circle, color: AppColors.violet, size: 32),
      onPressed: onAdd,
    ),
    onTap: onAdd,
  );
}

class _CartList extends ConsumerWidget {
  const _CartList({required this.cart, required this.onAdd, required this.onCreate});
  final Cart cart;
  final void Function(Product) onAdd;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      children: [
        if (cart.isEmpty)
          Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              context.s.searchToAdd,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, color: AppColors.muted),
            ),
          ),
        for (final l in cart.lines)
          ListTile(
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(AppSizes.controlRadius),
              child: ProductPicture(name: l.product.name, url: l.product.photoUrl, size: 48),
            ),
            title: Text(l.product.name),
            subtitle: Text(
              '${formatFcfa(l.product.sellingPrice)}${l.product.trackStock ? ' · ${context.s.stockQty(l.product.stockQuantity)}' : ''}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: context.s.less,
                  icon: const Icon(Icons.remove_circle_outline),
                  onPressed: () => ref.read(cartProvider.notifier).decrement(l.product.id),
                ),
                Text('${l.quantity}', key: Key('qty-${l.product.id}'), style: const TextStyle(fontSize: 18)),
                IconButton(
                  tooltip: context.s.more,
                  icon: const Icon(Icons.add_circle_outline),
                  onPressed: () => onAdd(l.product),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add),
            label: Text(context.s.createProduct),
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.cart, required this.onDiscount});
  final Cart cart;
  final VoidCallback onDiscount;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, String value, {Color? color, Key? key}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: AppColors.muted))),
          Text(value, key: key, style: TextStyle(color: color ?? AppColors.text, fontWeight: FontWeight.w600)),
        ],
      ),
    );
    return Material(
      color: AppColors.tint,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(context.s.subtotal, formatFcfa(cart.gross)),
              InkWell(
                onTap: cart.isEmpty ? null : onDiscount,
                child: row(
                  cart.discount > 0 ? context.s.discount : context.s.discountTapToAdd,
                  cart.discount > 0 ? '- ${formatFcfa(cart.discount)}' : formatFcfa(0),
                  color: cart.discount > 0 ? AppColors.success : null,
                  key: const Key('discount'),
                ),
              ),
              const Divider(),
              Row(
                children: [
                  Expanded(child: Text(context.s.total, style: titleStyle(size: 22))),
                  Text(formatFcfa(cart.net), key: const Key('total'), style: titleStyle(size: 28, color: AppColors.violet)),
                ],
              ),
              const SizedBox(height: 10),
              BigButton(
                label: checkoutLabel,
                icon: Icons.payments_outlined,
                onPressed: cart.isEmpty ? null : () => context.push(Routes.checkout),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Remise : montant fixe ou %. Renvoie (type, valeur).
class DiscountDialog extends StatefulWidget {
  const DiscountDialog({super.key, required this.type, required this.value});
  final String type;
  final int value;

  @override
  State<DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<DiscountDialog> {
  late String _type = widget.type == 'percent' ? 'percent' : 'fixed';
  late final _value = TextEditingController(text: widget.value == 0 ? '' : '${widget.value}');
  String? _error;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  void _ok() {
    final v = parseFcfa(_value.text) ?? 0;
    if (_type == 'percent' && v > 100) {
      setState(() => _error = context.s.max100);
      return;
    }
    Navigator.pop(context, (v == 0 ? 'none' : _type, v));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.s.discount),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(label: Text(context.s.amount), selected: _type == 'fixed', onSelected: (_) => setState(() => _type = 'fixed')),
            ChoiceChip(label: const Text('%'), selected: _type == 'percent', onSelected: (_) => setState(() => _type = 'percent')),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _value,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: context.s.discountValue,
            suffixText: _type == 'percent' ? '%' : 'FCFA',
          ),
        ),
        if (_error != null) Notice(_error!),
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, ('none', 0)), child: Text(context.s.noDiscount)),
      FilledButton(onPressed: _ok, child: Text(context.s.apply)),
    ],
  );
}
