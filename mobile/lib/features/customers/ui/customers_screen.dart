import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session.dart';
import '../../../core/router/router.dart';
import '../../../core/theme/app_theme.dart';
import '../../account/account_flow.dart' show messageFor;
import '../../account/ui/widgets.dart';
import '../customers_api.dart';
import 'common.dart';
import '../../../l10n/strings.dart';
import '../../../l10n/s_customers.dart';

String get addCustomerLabel => S.current.addCustomer;
String get debtsEntry => S.current.customerDebts;

/// Mes clients : recherche, solde de chacun, accès aux dettes (maquette "Clients").
class CustomersScreen extends ConsumerStatefulWidget {
  const CustomersScreen({super.key});

  @override
  ConsumerState<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends ConsumerState<CustomersScreen> {
  late final _search = TextEditingController(text: ref.read(customerSearchProvider));

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(customersProvider);
    final canCreate = ref.watch(sessionProvider.select((s) => s.can('customers.create')));
    return Scaffold(
      appBar: AppBar(title: Text(context.s.myCustomers)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _search,
              decoration: InputDecoration(prefixIcon: Icon(Icons.search), hintText: context.s.searchCustomer),
              onChanged: (v) => ref.read(customerSearchProvider.notifier).set(v.trim()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              color: AppColors.tintCoral,
              child: ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined, color: AppColors.coralDark),
                title: Text(debtsEntry),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.debts),
              ),
            ),
          ),
          Expanded(
            child: list.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Padding(
                padding: const EdgeInsets.all(24),
                child: NoNetwork(message: e is ApiException ? messageFor(e) : '$e', onRetry: () => ref.invalidate(customersProvider)),
              ),
              data: (items) => items.isEmpty
                  ? Center(child: Text(context.s.noCustomersYet, style: TextStyle(color: AppColors.muted)))
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, i) {
                        final c = items[i];
                        return ListTile(
                          leading: CircleAvatar(
                            backgroundColor: AppColors.tint,
                            child: Text(c.name.characters.first.toUpperCase(), style: const TextStyle(color: AppColors.violet)),
                          ),
                          title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (c.phone != null) Text(c.phone!),
                              BalanceText(c.balance),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await context.push(Routes.customer(c.id));
                            ref.invalidate(customersProvider);
                          },
                        );
                      },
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
                  label: addCustomerLabel,
                  icon: Icons.person_add_alt,
                  onPressed: () async {
                    final c = await showDialog<Customer>(context: context, builder: (_) => const CustomerDialog());
                    if (c != null) ref.invalidate(customersProvider);
                  },
                ),
              ),
            )
          : null,
    );
  }
}
