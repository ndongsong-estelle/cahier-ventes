import 'strings.dart';

/// Textes : more.
extension SMore on S {
  String get exportSales => t('Ventes (Excel)', 'Sales (Excel)');
  String exportError(bool network) => t(
    network
        ? 'Il faut du réseau pour exporter.'
        : 'L’export n’a pas pu être préparé.',
    network
        ? 'You need network to export.'
        : 'The export could not be prepared.',
  );
  String get export => t('Exporter', 'Export');
  String get thisWeek => t('Cette semaine', 'This week');
  String get excelHint => t(
    'Les fichiers Excel s’ouvrent directement, accents compris.',
    'The Excel files open directly, accents included.',
  );
  String get exportPayments => t('Paiements (Excel)', 'Payments (Excel)');
  String get exportDebts => t('Dettes (Excel)', 'Customer credit (Excel)');
  String get exportSummary => t('Récapitulatif (PDF)', 'Summary (PDF)');
  String get thisMonth => t('Ce mois', 'This month');
  String get lastMonth => t('Mois dernier', 'Last month');
  String get helpWhatsapp => t('Aide sur WhatsApp', 'Help on WhatsApp');
  String get changePin => t('Changer mon code secret', 'Change my PIN');
  String get deleteAccount => t('Supprimer mon compte', 'Delete my account');
  String get logoutQuestion => t('Se déconnecter ?', 'Sign out?');
  String get logoutExplain => t(
    'Rien n’est perdu : vous pourrez revenir avec votre numéro.',
    'Nothing is lost: you can come back with your number.',
  );
  String get stay => t('Rester', 'Stay');
  String get logout => t('Se déconnecter', 'Sign out');
  String get pinChanged => t('Code secret changé.', 'PIN changed.');
  String get deleteNeedsNetwork => t(
    'Il faut internet pour supprimer votre compte.',
    'You need internet to delete your account.',
  );
  String invitationsWaiting(int n) => t(
    n == 1 ? 'Une invitation vous attend' : '$n invitations vous attendent',
    n == 1
        ? 'An invitation is waiting for you'
        : '$n invitations are waiting for you',
  );
  String supportHelp(String phone) => t(
    "Bonjour, j'ai besoin d'aide avec Sellam Now. Mon numéro : $phone",
    'Hello, I need help with Sellam Now. My number: $phone',
  );
  String get privacy => t('Confidentialité', 'Privacy');
  String get appByLadons =>
      t('Sellam Now, par Ladons', 'Sellam Now, by Ladons');
  String version(String v) => t('Version $v', 'Version $v');
  String get currentPin => t('Code actuel', 'Current PIN');
  String get newPin => t('Nouveau code', 'New PIN');
  String get onceAgain => t('Encore une fois', 'Once again');
  String get change => t('Changer', 'Change');
  String get deleteAccountQuestion =>
      t('Supprimer votre compte ?', 'Delete your account?');
  String get deleteAccountExplain => t(
    'Votre compte est effacé. Si vous êtes seul dans votre magasin, le magasin et ses ventes sont effacés aussi.',
    'Your account is erased. If you are alone in your shop, the shop and its sales are erased too.',
  );
  String get yourPin => t('Votre code secret', 'Your PIN');
  String get keepAccount => t('Garder mon compte', 'Keep my account');
}
