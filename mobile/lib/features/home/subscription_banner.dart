import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/session.dart';
import '../../core/theme/app_theme.dart';
import '../account/ui/support.dart';

const expiredTitle = 'Votre abonnement a expiré';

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
            const Text(expiredTitle, style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.coralDark, fontSize: 17)),
            Text(
              s.salesBlocked
                  ? 'Les nouvelles ventes sont bloquées. Vous pouvez toujours consulter et encaisser les dettes.'
                  : 'Renouvelez-le dans les prochains jours pour continuer à vendre.',
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () => contactSupport(
                ref,
                "Bonjour, je souhaite renouveler mon abonnement Sellam Now pour le magasin ${s.shopName ?? ''}. Mon numéro : ${s.phone ?? ''}",
              ),
              icon: const Icon(Icons.chat_outlined),
              label: const Text('Contacter Ladons'),
            ),
          ],
        ),
      ),
    );
  }
}
