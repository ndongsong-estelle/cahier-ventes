import 'strings.dart';

/// Textes : vérification différée du numéro (message WhatsApp à l'aide, validé à la main).
extension SVerify on S {
  String get verifyMyNumberTitle =>
      t('Vérifier mon numéro', 'Verify my number');
  String get verifyOnWhatsapp =>
      t('Vérifier sur WhatsApp', 'Verify on WhatsApp');
  String verifyRemind(int left) => t(
    'Vérifiez votre numéro : envoyez-nous un message WhatsApp, c’est gratuit. Encore $left ventes avant que les nouvelles ventes soient mises en attente.',
    'Verify your number: send us a WhatsApp message, it is free. $left more sales before new sales are put on hold.',
  );
  String get verifyBlocked => t(
    'Nouvelles ventes en attente : vérifiez votre numéro en nous envoyant un message WhatsApp. Vos ventes, dettes et articles restent consultables.',
    'New sales are on hold: verify your number by sending us a WhatsApp message. Your sales, customer credit and products stay available.',
  );
  String get verifyBlockedSeller => t(
    'Nouvelles ventes en attente : le propriétaire du magasin doit vérifier son numéro sur WhatsApp.',
    'New sales are on hold: the shop owner must verify their number on WhatsApp.',
  );
  String get verifyAfterSend => t(
    'Message prêt dans WhatsApp : envoyez-le. Ladons valide votre numéro, généralement dans la journée.',
    'Message ready in WhatsApp: send it. Ladons verifies your number, usually the same day.',
  );
  String verifyMessage(String shop, String phone) => t(
    'Valider mon compte Sellam Now – $shop – $phone',
    'Verify my Sellam Now account – $shop – $phone',
  );
  String get phoneUnverifiedSale => t(
    'Vérifiez le numéro du propriétaire sur WhatsApp pour continuer à vendre.',
    'Verify the owner’s number on WhatsApp to keep selling.',
  );
  String get verifyHint => t(
    'Gratuit : un simple message WhatsApp depuis votre numéro.',
    'Free: just a WhatsApp message from your number.',
  );
}
