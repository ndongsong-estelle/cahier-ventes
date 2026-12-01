import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/providers.dart';
import '../../../core/ui/contact.dart';

/// Ouvre WhatsApp vers l'aide avec un message prérempli.
Future<void> contactSupport(WidgetRef ref, String text) async {
  final number =
      ref.read(supportWhatsappProvider) ?? AppConfig.supportWhatsapp;
  await ref.read(urlOpenerProvider)(whatsAppUri(number, text));
}
