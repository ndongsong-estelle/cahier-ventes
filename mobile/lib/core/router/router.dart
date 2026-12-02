import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/account/ui/create_account_screen.dart';
import '../../features/account/ui/new_pin_screen.dart';
import '../../features/account/ui/otp_screen.dart';
import '../../features/account/ui/phone_screen.dart';
import '../../features/account/ui/pin_login_screen.dart';
import '../../features/account/ui/whatsapp_screen.dart';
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
import '../../features/store/ui/invitations_screen.dart';
import '../../features/store/ui/members_screen.dart';
import '../../features/store/ui/store_screen.dart';
import '../auth/session.dart';
import '../theme/brand.dart';
import 'home_shell.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_common.dart';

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
  static const more = '/plus';
  static const store = '/magasin';
  static const members = '/collaborateurs';
  static const invitations = '/invitations';
  static const exports = '/exporter';
  static const newProduct = '/produit/nouveau';
  static const newSale = '/vente-nouvelle';
  static const checkout = '/vente-nouvelle/encaisser';
  static const pending = '/en-attente';
  static String sale(String id) => '/ventes/$id';
  static String product(String id) => '/produit/$id';
}

GoRouter buildRouter({
  required SessionState Function() session,
  required Listenable refresh,
}) {
  return GoRouter(
    initialLocation: Routes.loading,
    refreshListenable: refresh,
    errorBuilder: (context, state) => const NotFoundScreen(),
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

String get notFoundText => S.current.pageNotFound;

/// Adresse inconnue (par exemple un ancien écran de la v4) : retour à l'accueil.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(notFoundText)),
    body: Center(
      child: TextButton(
        onPressed: () => context.go(Routes.today),
        child: Text(context.s.backHome),
      ),
    ),
  );
}
