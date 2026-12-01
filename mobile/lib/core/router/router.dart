import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/account/ui/create_account_screen.dart';
import '../../features/account/ui/new_pin_screen.dart';
import '../../features/account/ui/otp_screen.dart';
import '../../features/account/ui/phone_screen.dart';
import '../../features/account/ui/pin_login_screen.dart';
import '../../features/account/ui/whatsapp_screen.dart';
import '../../features/articles/ui/article_screen.dart';
import '../../features/bilan/ui/bilan_screen.dart';
import '../../features/debts/ui/person_screen.dart';
import '../../features/customers/ui/customer_screen.dart';
import '../../features/customers/ui/customers_screen.dart';
import '../../features/customers/ui/debts_list_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/more/export_screen.dart';
import '../../features/more/more_screen.dart';
import '../../features/products/ui/product_form_screen.dart';
import '../../features/products/ui/products_screen.dart';
import '../../features/sales/ui/checkout_screen.dart';
import '../../features/sales/ui/new_sale_screen.dart';
import '../../features/sales/ui/pending_screen.dart';
import '../../features/sales/ui/sale_screen.dart';
import '../../features/receipt/ui/receipt_screen.dart';
import '../../features/sale/ui/sale_detail_screen.dart';
import '../../features/sell/ui/sell_screen.dart';
import '../../features/settings/ui/settings_screen.dart';
import '../../features/store/ui/invitations_screen.dart';
import '../../features/store/ui/members_screen.dart';
import '../../features/store/ui/store_screen.dart';
import '../../features/settings/ui/technical_screen.dart';
import '../auth/session.dart';
import '../theme/brand.dart';
import 'home_shell.dart';

abstract final class Routes {
  static const loading = '/chargement';
  static const account = '/compte';
  static const accountSms = '/compte/sms';
  static const accountWhatsapp = '/compte/whatsapp';
  static const accountCreate = '/compte/creer';
  static const accountPin = '/compte/code';
  static const accountNewPin = '/compte/nouveau-code';
  static const today = '/';
  static const debts = '/dettes';
  static const customers = '/clients';
  static String customer(String id) => '/client/$id';
  static const articles = '/articles';
  static const settings = '/reglages';
  static const more = '/plus';
  static const store = '/magasin';
  static const members = '/collaborateurs';
  static const invitations = '/invitations';
  static const exports = '/exporter';
  static const technical = '/reglages/technique';
  static const sell = '/vendre';
  static const bilan = '/bilan';
  static String saleDetail(String id) => '/vente/$id';
  static String editSale(String id) => '/vente/$id/modifier';
  static String person(String id) => '/personne/$id';
  static const newArticle = '/article/nouveau';
  static const newProduct = '/produit/nouveau';
  static const newSale = '/vente-nouvelle';
  static const checkout = '/vente-nouvelle/encaisser';
  static const pending = '/en-attente';
  static String sale(String id) => '/ventes/$id';
  static String product(String id) => '/produit/$id';
  static String article(String id) => '/article/$id';
  static String receipt(String id) => '/vente/$id/recu';
}

GoRouter buildRouter({
  required SessionState Function() session,
  required Listenable refresh,
}) {
  return GoRouter(
    initialLocation: Routes.loading,
    refreshListenable: refresh,
    redirect: (context, state) {
      final s = session();
      final here = state.matchedLocation;
      final inAccount = here.startsWith(Routes.account);
      switch (s.status) {
        case SessionStatus.loading:
          return here == Routes.loading ? null : Routes.loading;
        case SessionStatus.loggedOut:
          return inAccount ? null : Routes.account;
        case SessionStatus.loggedIn:
          if (s.mustChangePin || s.needsPin) {
            return here == Routes.accountNewPin ? null : Routes.accountNewPin;
          }
          return inAccount || here == Routes.loading ? Routes.today : null;
      }
    },
    routes: [
      GoRoute(
        path: Routes.loading,
        builder: (_, _) => LoadingScreen(message: session().notice),
      ),
      GoRoute(
        path: Routes.account,
        builder: (_, _) => const PhoneScreen(),
        routes: [
          GoRoute(path: 'sms', builder: (_, _) => const OtpScreen()),
          GoRoute(path: 'whatsapp', builder: (_, _) => const WhatsAppScreen()),
          GoRoute(
            path: 'creer',
            builder: (_, _) => const CreateAccountScreen(),
          ),
          GoRoute(path: 'code', builder: (_, _) => const PinLoginScreen()),
          GoRoute(
            path: 'nouveau-code',
            builder: (_, _) => const NewPinScreen(),
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => HomeShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.today,
                builder: (_, _) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.articles,
                builder: (_, _) => const ProductsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.customers,
                builder: (_, _) => const CustomersScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.more, builder: (_, _) => const MoreScreen()),
            ],
          ),
        ],
      ),
      GoRoute(path: Routes.debts, builder: (_, _) => const DebtsListScreen()),
      GoRoute(
        path: '/client/:id',
        builder: (_, s) => CustomerScreen(customerId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.newSale,
        builder: (_, _) => const NewSaleScreen(),
        routes: [
          GoRoute(path: 'encaisser', builder: (_, _) => const CheckoutScreen()),
        ],
      ),
      GoRoute(path: Routes.pending, builder: (_, _) => const PendingOpsScreen()),
      GoRoute(
        path: '/ventes/:id',
        builder: (_, s) => SaleScreen(saleId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.newProduct,
        builder: (_, _) => const ProductFormScreen(),
      ),
      GoRoute(
        path: '/produit/:id',
        builder: (_, s) => ProductFormScreen(productId: s.pathParameters['id']),
      ),
      GoRoute(path: Routes.store, builder: (_, _) => const StoreScreen()),
      GoRoute(path: Routes.exports, builder: (_, _) => const ExportScreen()),
      GoRoute(path: Routes.members, builder: (_, _) => const MembersScreen()),
      GoRoute(
        path: Routes.invitations,
        builder: (_, _) => const InvitationsScreen(),
      ),
      GoRoute(
        path: Routes.settings,
        builder: (_, _) => const SettingsScreen(),
        routes: [
          GoRoute(
            path: 'technique',
            builder: (_, _) => const TechnicalScreen(),
          ),
        ],
      ),
      GoRoute(path: Routes.sell, builder: (_, _) => const SellScreen()),
      GoRoute(path: Routes.bilan, builder: (_, _) => const BilanScreen()),
      GoRoute(
        path: Routes.newArticle,
        builder: (_, _) => const ArticleScreen(),
      ),
      GoRoute(
        path: '/article/:id',
        builder: (_, s) => ArticleScreen(articleId: s.pathParameters['id']),
      ),
      GoRoute(
        path: '/personne/:id',
        builder: (_, s) => PersonScreen(personId: s.pathParameters['id']!),
      ),
      GoRoute(
        path: '/vente/:id',
        builder: (_, s) => SaleDetailScreen(saleId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'modifier',
            builder: (_, s) => SellScreen(saleId: s.pathParameters['id']),
          ),
          GoRoute(
            path: 'recu',
            builder: (_, s) => ReceiptScreen(saleId: s.pathParameters['id']!),
          ),
        ],
      ),
    ],
  );
}

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) => message == null
      ? const BrandSplash()
      : Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (message != null) ...[
            const SizedBox(height: 16),
            Text(message!, style: const TextStyle(fontSize: 20)),
          ],
        ],
      ),
    ),
  );
}

/// Écran pas encore construit (remplacé par son ticket).
class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(title)),
    body: const SizedBox.shrink(),
  );
}
