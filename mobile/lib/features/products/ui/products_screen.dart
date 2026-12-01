import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/format/fcfa.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../product.dart';
import '../products_api.dart';
import 'product_picture.dart';

const addProductLabel = 'Ajouter un article';
const offlineProducts = 'Pas de réseau : voici vos derniers articles connus.';

/// Mes articles : recherche, grille de photos, prix et état du stock (maquette "Articles").
class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  late final _search = TextEditingController(text: ref.read(productSearchProvider));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final canCreate = ref.watch(sessionProvider.select((s) => s.can('products.create')));
    return Scaffold(
      appBar: AppBar(title: const Text('Mes articles')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Rechercher un article…',
              ),
              onChanged: (v) => ref.read(productSearchProvider.notifier).set(v.trim()),
            ),
          ),
          Expanded(
            child: products.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: NoNetwork(
                  message: e is ApiException ? messageFor(e) : '$e',
                  onRetry: () => ref.invalidate(productsProvider),
                ),
              ),
              data: (r) => RefreshIndicator(
                onRefresh: () async => ref.invalidate(productsProvider),
                child: _Grid(items: r.items, offline: r.offline),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: canCreate
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: BigButton(
                  label: addProductLabel,
                  icon: Icons.add,
                  onPressed: () async {
                    await context.push(Routes.newProduct);
                    ref.invalidate(productsProvider);
                  },
                ),
              ),
            )
          : null,
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.items, required this.offline});
  final List<Product> items;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(32),
        children: [
          if (offline) const Notice(offlineProducts, color: AppColors.muted),
          const Text(
            'Ajoutez vos articles avec un prix (et une photo si vous voulez) : ils seront prêts pour vos ventes.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 17, color: AppColors.muted),
          ),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        if (offline)
          const SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(child: Notice(offlineProducts, color: AppColors.muted)),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.70,
            ),
            itemCount: items.length,
            itemBuilder: (context, i) => ProductCard(
              product: items[i],
              onTap: () => context.push(Routes.product(items[i].id)),
            ),
          ),
        ),
      ],
    );
  }
}

/// Carte de la grille : photo, nom, prix, ligne de stock.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onTap});
  final Product product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final warn = product.isOut || product.isLow;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ProductPicture(name: product.name, url: product.photoUrl),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.navy),
                  ),
                  Text(
                    formatFcfa(product.sellingPrice),
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.violet),
                  ),
                  Text(
                    stockText(product),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      color: warn ? AppColors.coralDark : AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
