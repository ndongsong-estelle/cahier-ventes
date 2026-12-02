import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/session.dart';
import '../../core/theme/app_theme.dart';
import '../account/ui/support.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_home.dart';

String get expiredTitle => S.current.subscriptionExpired;

/// Bandeau d'abonnement expiré avec un bouton WhatsApp vers l'aide (03 Ajouts au MVP).
class SubscriptionBanner extends ConsumerWidget {
  const SubscriptionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    if (s.subscription != 'expired') return const SizedBox.shrink();
    return Card(
      color: AppColors.tintCoral,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(expiredTitle, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.coralDark, fontSize: 17)),
            Text(
              s.salesBlocked
                  ? context.s.salesBlocked
                  : context.s.renewSoon,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => contactSupport(
                ref,
                context.s.supportRenew(s.shopName ?? '', s.phone ?? ''),
              ),
              icon: const Icon(Icons.chat_outlined),
              label: Text(context.s.contactLadons),
            ),
          ],
        ),
      ),
    );
  }
}
