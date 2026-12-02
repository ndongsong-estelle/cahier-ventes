import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';
import 'sales_api.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_sales.dart';

/// Télécharge le reçu PDF (accès contrôlé par le serveur) et ouvre la feuille de partage (WhatsApp au choix).
Future<void> shareReceipt(BuildContext context, WidgetRef ref, String saleId, String number) async {
  final s = context.s; // lu avant l'attente : le contexte peut disparaître pendant le téléchargement
  try {
    final pdf = await ref.read(salesApiProvider).receipt(saleId);
    await ref.read(sharerProvider).sharePdf(
      pdf,
      name: 'recu-$number',
      text: s.yourReceipt(number),
    );
  } on ApiException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          s.receiptError(e.isNetwork),
        ),
      ),
    );
  }
}
