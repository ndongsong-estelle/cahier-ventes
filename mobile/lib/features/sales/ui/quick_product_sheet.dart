import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../../../core/format/fcfa.dart';
import '../../../core/providers.dart';
import '../../account/ui/widgets.dart';
import '../../products/product.dart';
import '../../products/ui/product_form_screen.dart' show stockHelp;
import '../sale_queue.dart';

/// Créer un article pendant la vente (01 §4) : nom, photo, prix, quantité facultative.
/// L'article part dans la file d'envoi (même sans réseau) et revient à l'appelant pour le panier.
class QuickProductSheet extends ConsumerStatefulWidget {
  const QuickProductSheet({super.key, this.initialName = ''});
  final String initialName;

  @override
  ConsumerState<QuickProductSheet> createState() => _QuickProductSheetState();
}

class _QuickProductSheetState extends ConsumerState<QuickProductSheet> {
  late final _name = TextEditingController(text: widget.initialName);
  final _price = TextEditingController();
  final _quantity = TextEditingController();
  String? _photo;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final price = parseFcfa(_price.text);
    final q = _quantity.text.trim();
    String? problem;
    if (_name.text.trim().isEmpty) {
      problem = "Écrivez le nom de l'article.";
    } else if (price == null || price <= 0) {
      problem = 'Le prix de vente doit être plus grand que 0.';
    } else if (q.isNotEmpty && !RegExp(r'^\d+$').hasMatch(q)) {
      problem = 'La quantité est un nombre entier.';
    }
    setState(() => _error = problem);
    if (problem != null) return;
    setState(() => _busy = true);

    final id = const Uuid().v4();
    final quantity = q.isEmpty ? null : int.parse(q);
    final product = Product(
      id: id,
      name: _name.text.trim(),
      sellingPrice: price!,
      trackStock: quantity != null,
      stockQuantity: quantity,
      stockState: quantity == null ? 'untracked' : (quantity == 0 ? 'out' : 'ok'),
    );
    final queue = ref.read(saleQueueProvider.notifier);
    await queue.add(
      PendingOp(
        id: id,
        kind: 'product',
        path: '/products',
        body: {
          'id': id,
          'name': product.name,
          'selling_price': price,
          'stock_quantity': quantity,
        },
        label: 'Nouvel article : ${product.name}',
        createdAt: DateTime.now(),
      ),
    );
    final photo = _photo;
    if (photo != null) {
      await queue.add(
        PendingOp(
          id: const Uuid().v4(),
          kind: 'photo',
          path: '/products/$id/photo',
          file: photo,
          label: 'Photo : ${product.name}',
          createdAt: DateTime.now(),
        ),
      );
    }
    // Création de l'article et vente : deux opérations distinctes, envoyées dans l'ordre.
    await queue.flush();
    if (mounted) Navigator.pop(context, product);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      left: 20,
      right: 20,
      top: 16,
      bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
    ),
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Nouvel article', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: "Nom de l'article *"),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Prix de vente *', suffixText: 'FCFA'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _quantity,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantité en stock', helperText: stockHelp),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final p = await ref.read(photoServiceProvider).pick();
                if (p != null) setState(() => _photo = p);
              },
              icon: Icon(_photo == null ? Icons.photo_camera_outlined : Icons.check_circle),
              label: Text(_photo == null ? 'Ajouter une photo' : 'Photo ajoutée'),
            ),
          ),
          if (_error != null) Notice(_error!),
          const SizedBox(height: 8),
          BigButton(
            label: 'Ajouter au panier',
            icon: Icons.add_shopping_cart,
            busy: _busy,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );
}
