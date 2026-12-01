import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_client.dart';
import '../../core/providers.dart';
import 'sales_api.dart';

/// Télécharge le reçu PDF (accès contrôlé par le serveur) et ouvre la feuille de partage (WhatsApp au choix).
Future<void> shareReceipt(BuildContext context, WidgetRef ref, String saleId, String number) async {
  try {
    final pdf = await ref.read(salesApiProvider).receipt(saleId);
    await ref.read(sharerProvider).sharePdf(
      pdf,
      name: 'recu-$number',
      text: 'Votre reçu $number',
    );
  } on ApiException catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          e.isNetwork ? 'Il faut du réseau pour préparer le reçu.' : 'Le reçu n’a pas pu être préparé.',
        ),
      ),
    );
  }
}
