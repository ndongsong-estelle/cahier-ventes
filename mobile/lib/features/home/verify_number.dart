import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/auth/session.dart';
import '../../core/config/app_config.dart';
import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/contact.dart';
import '../../l10n/s_common.dart';
import '../../l10n/s_verify.dart';
import '../../l10n/strings.dart';
import '../account/ui/widgets.dart';

/// Ouvre WhatsApp vers le numéro d'aide avec « Valider mon compte Sellam Now – magasin – numéro ».
/// Le message part du numéro du commerçant : c'est la preuve ; Ladons valide dans /admin.
Future<void> verifyOnWhatsapp(BuildContext context, WidgetRef ref) async {
  final s = context.s;
  final messenger = ScaffoldMessenger.of(context);
  final session = ref.read(sessionProvider);
  var number = ref.read(supportWhatsappProvider) ?? AppConfig.supportWhatsapp;
  if (number.isEmpty) {
    // Numéro d'aide pas encore connu sur ce téléphone : on le demande au serveur.
    try {
      number = (await ref.read(authApiProvider).config()).supportWhatsapp ?? '';
      if (number.isNotEmpty) {
        ref.read(supportWhatsappProvider.notifier).set(number);
      }
    } catch (_) {
      // Sans réseau : WhatsApp s'ouvrira quand même, sans destinataire.
    }
  }
  await ref.read(urlOpenerProvider)(
    whatsAppUri(
      number,
      s.verifyMessage(session.shopName ?? s.myShop, session.phone ?? ''),
    ),
  );
  messenger.showSnackBar(SnackBar(content: Text(s.verifyAfterSend)));
}

/// Bandeau de relance (à partir du seuil) puis de mise en attente des nouvelles ventes.
class VerifyNumberBanner extends ConsumerWidget {
  const VerifyNumberBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final gate = session.phoneCheck;
    if (!gate.remind && !gate.blocked) return const SizedBox.shrink();
    final owner = session.isOwner;
    return Card(
      key: const Key('verify-banner'),
      color: gate.blocked ? AppColors.tintCoral : AppColors.tint,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              gate.blocked
                  ? (owner
                        ? context.s.verifyBlocked
                        : context.s.verifyBlockedSeller)
                  : context.s.verifyRemind(gate.salesLeft),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: gate.blocked ? AppColors.coralDark : AppColors.navy,
              ),
            ),
            if (owner) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => verifyOnWhatsapp(context, ref),
                icon: const Icon(Icons.chat_outlined),
                label: Text(context.s.verifyOnWhatsapp),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// À la place de l'écran de vente quand les nouvelles ventes sont en attente de vérification.
class VerifyNumberBlockedPanel extends ConsumerWidget {
  const VerifyNumberBlockedPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owner = ref.watch(sessionProvider).isOwner;
    return ListView(
      key: const Key('verify-blocked'),
      padding: const EdgeInsets.all(24),
      children: [
        const Icon(
          Icons.verified_user_outlined,
          size: 56,
          color: AppColors.violet,
        ),
        const SizedBox(height: 12),
        Text(
          owner ? context.s.verifyBlocked : context.s.verifyBlockedSeller,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18),
        ),
        if (owner) ...[
          const SizedBox(height: 20),
          BigButton(
            label: context.s.verifyOnWhatsapp,
            icon: Icons.chat_outlined,
            onPressed: () => verifyOnWhatsapp(context, ref),
          ),
          const SizedBox(height: 8),
          Text(
            context.s.verifyHint,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.muted),
          ),
        ],
      ],
    );
  }
}
