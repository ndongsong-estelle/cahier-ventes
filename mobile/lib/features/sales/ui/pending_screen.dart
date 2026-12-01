import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/dates.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../products/product.dart';
import '../cart.dart';
import '../sale_queue.dart';
import 'checkout_screen.dart' show refusalText;

const retryLabel = 'Renvoyer maintenant';
const fixLabel = 'Corriger la vente';
const dropLabel = 'Abandonner';

/// File "En attente d'envoi" : ce qui attend le réseau, et ce que le serveur a refusé (avec la raison).
class PendingOpsScreen extends ConsumerWidget {
  const PendingOpsScreen({super.key});

  /// Une vente refusée revient dans le panier pour être corrigée (nouvel envoi = nouvelle vente).
  Future<void> _fix(BuildContext context, WidgetRef ref, PendingOp op) async {
    final cart = ref.read(cartProvider.notifier)..clear();
    for (final line in (op.body['items'] as List? ?? const [])) {
      final m = line as Map;
      final qty = (m['quantity'] as num).toInt();
      final p = Product(
        id: m['product_id'] as String,
        name: (m['name'] as String?) ?? 'Article',
        sellingPrice: (m['unit_price'] as num?)?.toInt() ?? 0,
      );
      for (var i = 0; i < qty; i++) {
        cart.add(p);
      }
    }
    await ref.read(saleQueueProvider.notifier).remove(op.id);
    if (context.mounted) context.go(Routes.newSale);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ops = ref.watch(saleQueueProvider);
    final queue = ref.read(saleQueueProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: const Text('En attente d’envoi')),
      body: ops.isEmpty
          ? const Center(
              child: Text('Tout est envoyé.', style: TextStyle(fontSize: 17, color: AppColors.muted)),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final op in ops)
                  Card(
                    color: op.refused ? AppColors.tintCoral : null,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                op.refused ? Icons.error_outline : Icons.schedule,
                                color: op.refused ? AppColors.coralDark : AppColors.violet,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(op.label, style: const TextStyle(fontWeight: FontWeight.w600))),
                            ],
                          ),
                          Text(
                            op.refused ? 'Refusée' : 'En attente · ${formatTime(op.createdAt)}',
                            style: TextStyle(color: op.refused ? AppColors.coralDark : AppColors.muted),
                          ),
                          if (op.refused)
                            Text(refusalText(op.toException()), style: const TextStyle(color: AppColors.text)),
                          if (op.refused)
                            Wrap(
                              spacing: 8,
                              children: [
                                if (op.kind == 'sale')
                                  FilledButton(onPressed: () => _fix(context, ref, op), child: const Text(fixLabel)),
                                TextButton(onPressed: () => queue.remove(op.id), child: const Text(dropLabel)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: queue.flush,
                  icon: const Icon(Icons.cloud_upload_outlined),
                  label: const Text(retryLabel),
                ),
              ],
            ),
    );
  }
}
