import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../product.dart';
import '../products_api.dart';
import 'product_picture.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_common.dart';
import '../../../l10n/s_products.dart';

String get moreDetailsLabel => S.current.moreDetails;
String get stockHelp => S.current.stockHelp;
String get setZeroLabel => S.current.setStockZero;
String get adjustLabel => S.current.adjustStock;

/// Créer ou modifier un article (01 §3) : formulaire court, détails repliés sans perte.
class ProductFormScreen extends ConsumerWidget {
  const ProductFormScreen({super.key, this.productId});
  final String? productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = productId;
    if (id == null) return const _ProductForm(product: null);
    final product = ref.watch(productProvider(id));
    return product.when(
      data: (p) => _ProductForm(key: ValueKey(p.id), product: p),
      loading: () => Scaffold(
        appBar: AppBar(title: Text(context.s.product)),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(title: Text(context.s.product)),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: NoNetwork(
            message: e is ApiException ? messageFor(e) : '$e',
            onRetry: () => ref.invalidate(productProvider(id)),
          ),
        ),
      ),
    );
  }
}

class _ProductForm extends ConsumerStatefulWidget {
  const _ProductForm({super.key, required this.product});
  final Product? product;

  @override
  ConsumerState<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends ConsumerState<_ProductForm> {
  late Product? _product = widget.product;
  late final _name = TextEditingController(text: _product?.name);
  late final _price = TextEditingController(
    text: _product == null ? '' : '${_product!.sellingPrice}',
  );
  final _quantity = TextEditingController();
  late final _category = TextEditingController(text: _product?.categoryName);
  late final _purchase = TextEditingController(
    text: _product?.purchasePrice == null ? '' : '${_product!.purchasePrice}',
  );
  late final _sku = TextEditingController(text: _product?.sku);
  late final _description = TextEditingController(text: _product?.description);
  late final _threshold = TextEditingController(
    text: _product?.lowStockThreshold == null ? '' : '${_product!.lowStockThreshold}',
  );
  late bool _details = _product != null &&
      [_product!.categoryName, _product!.sku, _product!.description, _product!.lowStockThreshold]
          .any((v) => v != null && '$v'.isNotEmpty);
  String? _photo;
  bool _busy = false;
  String? _error;

  bool get _isNew => widget.product == null;

  @override
  void initState() {
    super.initState();
    _quantity.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _quantity, _category, _purchase, _sku, _description, _threshold]) {
      c.dispose();
    }
    super.dispose();
  }

  int? _int(TextEditingController c) {
    final t = c.text.trim();
    return t.isEmpty ? null : parseFcfa(t);
  }

  Future<void> _pickPhoto() async {
    final path = await ref.read(photoServiceProvider).pick();
    if (path != null) setState(() => _photo = path);
  }

  Future<void> _save() async {
    final price = _int(_price);
    final qText = _quantity.text.trim();
    String? problem;
    if (_name.text.trim().isEmpty) {
      problem = context.s.nameRequired;
    } else if (price == null || price <= 0) {
      problem = context.s.priceRequired;
    } else if (qText.isNotEmpty && !RegExp(r'^\d+$').hasMatch(qText)) {
      problem = context.s.quantityWhole;
    }
    setState(() => _error = problem);
    if (problem != null) return;

    final canPurchase = ref.read(sessionProvider).can('purchase_price');
    final tracked = _isNew ? qText.isNotEmpty : (_product?.trackStock ?? false);
    final body = <String, dynamic>{
      'name': _name.text.trim(),
      'selling_price': price,
      'category_name': _category.text.trim().isEmpty ? null : _category.text.trim(),
      'sku': _sku.text.trim().isEmpty ? null : _sku.text.trim(),
      'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      'low_stock_threshold': tracked ? _int(_threshold) : null,
      if (canPurchase) 'purchase_price': _int(_purchase),
    };
    setState(() => _busy = true);
    final api = ref.read(productsApiProvider);
    try {
      var saved = _isNew
          ? await api.create({
              'id': const Uuid().v4(),
              ...body,
              // Champ vide = stock non suivi : on envoie null, jamais 0.
              'stock_quantity': qText.isEmpty ? null : int.parse(qText),
            })
          : await api.update(_product!.id, body);
      final photo = _photo;
      if (photo != null) saved = await api.uploadPhoto(saved.id, photo);
      if (!mounted) return;
      ref.invalidate(productsProvider);
      if (_isNew) {
        context.pop(saved);
      } else {
        setState(() {
          _product = saved;
          _photo = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.s.productSaved)));
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _move(String type, {int? quantity, String? reason}) async {
    try {
      final p = await ref
          .read(productsApiProvider)
          .move(_product!.id, type, quantity: quantity, reason: reason);
      ref.invalidate(productsProvider);
      if (mounted) setState(() => _product = p);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = messageFor(e));
    }
  }

  Future<void> _askAndMove(String type, String title, {bool reason = false}) async {
    final r = await showDialog<(int, String?)>(
      context: context,
      builder: (_) => StockDialog(title: title, askReason: reason),
    );
    if (r != null) await _move(type, quantity: r.$1, reason: r.$2);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(sessionProvider);
    final editable = _isNew ? s.can('products.create') : s.can('products.update');
    final p = _product;
    final tracked = _isNew ? _quantity.text.trim().isNotEmpty : (p?.trackStock ?? false);
    return Scaffold(
      appBar: AppBar(title: Text(_isNew ? context.s.newProduct : context.s.product)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Center(
            child: GestureDetector(
              onTap: editable ? _pickPhoto : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppSizes.cardRadius),
                child: ProductPicture(
                  name: _name.text.isEmpty ? '?' : _name.text,
                  url: p?.photoUrl,
                  localPath: _photo,
                  size: 120,
                ),
              ),
            ),
          ),
          if (editable)
            Center(
              child: TextButton.icon(
                onPressed: _pickPhoto,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(_photo == null && p?.photoUrl == null ? context.s.addPhoto : context.s.changePhoto),
              ),
            ),
          TextField(
            controller: _name,
            enabled: editable,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 120,
            decoration: InputDecoration(labelText: context.s.productName, counterText: ''),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _price,
            enabled: editable,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: context.s.sellingPrice, suffixText: 'FCFA'),
          ),
          const SizedBox(height: 14),
          if (_isNew)
            TextField(
              controller: _quantity,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.s.stockQuantity, helperText: stockHelp),
            )
          else if (p != null)
            _StockCard(
              product: p,
              canAdjust: s.can('stock.adjust'),
              onAdjust: () => _askAndMove('adjust', adjustLabel, reason: true),
              onAdd: () => _askAndMove('in', context.s.addStock),
              onTrack: () => _askAndMove('track', context.s.trackStock),
              onZero: () => _move('track', quantity: 0, reason: setZeroLabel),
              onUntrack: () => _move('untrack', reason: context.s.stockNoLongerTracked),
            ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => setState(() => _details = !_details),
            icon: Icon(_details ? Icons.expand_less : Icons.expand_more),
            label: Text(moreDetailsLabel),
          ),
          // Replier masque les champs sans effacer ce qui est saisi (les contrôleurs restent).
          if (_details) ...[
            TextField(
              controller: _category,
              enabled: editable,
              decoration: InputDecoration(labelText: context.s.category),
            ),
            const SizedBox(height: 12),
            if (s.can('purchase_price')) ...[
              TextField(
                controller: _purchase,
                enabled: editable,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: context.s.costPrice, suffixText: 'FCFA'),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _sku,
              enabled: editable,
              decoration: InputDecoration(labelText: context.s.sku),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: editable,
              maxLines: 3,
              decoration: InputDecoration(labelText: context.s.description),
            ),
            if (tracked) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _threshold,
                enabled: editable,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.s.lowStockThreshold,
                  helperText: context.s.lowStockHelp,
                ),
              ),
            ],
          ],
          if (_error != null) Notice(_error!),
          const SizedBox(height: 16),
          if (editable)
            BigButton(
              label: _isNew ? context.s.addThisProduct : context.s.save,
              icon: Icons.check,
              busy: _busy,
              onPressed: _save,
            )
          else
            Text(
              context.s.readOnlyProduct,
              style: TextStyle(color: AppColors.muted),
            ),
        ],
      ),
    );
  }
}

class _StockCard extends StatelessWidget {
  const _StockCard({
    required this.product,
    required this.canAdjust,
    required this.onAdjust,
    required this.onAdd,
    required this.onTrack,
    required this.onZero,
    required this.onUntrack,
  });

  final Product product;
  final bool canAdjust;
  final VoidCallback onAdjust;
  final VoidCallback onAdd;
  final VoidCallback onTrack;
  final VoidCallback onZero;
  final VoidCallback onUntrack;

  @override
  Widget build(BuildContext context) {
    final warn = product.isOut || product.isLow;
    return Card(
      color: warn ? AppColors.tintCoral : AppColors.tint,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              stockText(product),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: warn ? AppColors.coralDark : AppColors.navy,
              ),
            ),
            if (canAdjust) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: product.trackStock
                    ? [
                        OutlinedButton(onPressed: onAdd, child: Text(context.s.addStock)),
                        OutlinedButton(onPressed: onAdjust, child: Text(adjustLabel)),
                        TextButton(onPressed: onUntrack, child: Text(context.s.untrackStock)),
                      ]
                    : [
                        OutlinedButton(onPressed: onTrack, child: Text(context.s.trackStock)),
                        OutlinedButton(onPressed: onZero, child: Text(setZeroLabel)),
                      ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Quantité (et motif si demandé). Renvoie (quantité, motif).
class StockDialog extends StatefulWidget {
  const StockDialog({super.key, required this.title, this.askReason = false});
  final String title;
  final bool askReason;

  @override
  State<StockDialog> createState() => _StockDialogState();
}

class _StockDialogState extends State<StockDialog> {
  final _q = TextEditingController();
  final _reason = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _q.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _ok() {
    final q = int.tryParse(_q.text.trim());
    if (q == null || q < 0) {
      setState(() => _error = context.s.enterQuantity);
      return;
    }
    if (widget.askReason && _reason.text.trim().isEmpty) {
      setState(() => _error = context.s.enterReason);
      return;
    }
    Navigator.pop(context, (q, widget.askReason ? _reason.text.trim() : null));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _q,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: widget.askReason ? context.s.newQuantity : context.s.quantity,
            ),
          ),
          if (widget.askReason) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              decoration: InputDecoration(labelText: context.s.reason),
            ),
          ],
          if (_error != null) Notice(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(context.s.close)),
      FilledButton(onPressed: _ok, child: Text(context.s.save)),
    ],
  );
}
