import 'strings.dart';

/// Textes : home.
extension SHome on S {
  String get periodToday => t('Aujourd\'hui', 'Today');
  String get addProduct => t('Ajouter un article', 'Add a product');
  String get seeCustomers => t('Voir mes clients', 'See my customers');
  String get yourSalesToday => t('Vos ventes du jour', 'Your sales today');
  String get sales => t('Ventes', 'Sales');
  String get collected => t('Encaissé', 'Collected');
  String get customersOnCredit =>
      t('Clients avec dette', 'Customers on credit');
  String estimatedProfit(String amount) =>
      t('Bénéfice brut estimé : $amount', 'Estimated gross profit: $amount');
  String profitCoverage(int percent) => t(
    'calculé sur $percent % de vos ventes',
    'based on $percent% of your sales',
  );
  String get quickActions => t('Actions rapides', 'Quick actions');
  String get latestSales => t('Dernières ventes', 'Latest sales');
  String get noSalesYet => t('Pas encore de vente.', 'No sales yet.');
  String get stockAlerts => t('Alertes stock', 'Stock alerts');
  String get periodYesterday => t('Hier', 'Yesterday');
  String get periodWeek => t('Semaine', 'Week');
  String get periodMonth => t('Mois', 'Month');
  String get periodCustom => t('Période', 'Custom');
  String get subscriptionExpired =>
      t('Votre abonnement a expiré', 'Your subscription has expired');
  String get salesBlocked => t(
    'Les nouvelles ventes sont bloquées. Vous pouvez toujours consulter et encaisser les dettes.',
    'New sales are blocked. You can still view your data and collect customer credit.',
  );
  String get renewSoon => t(
    'Renouvelez-le dans les prochains jours pour continuer à vendre.',
    'Renew it in the next few days to keep selling.',
  );
  String supportRenew(String shop, String phone) => t(
    'Bonjour, je souhaite renouveler mon abonnement Sellam Now pour le magasin $shop. Mon numéro : $phone',
    'Hello, I would like to renew my Sellam Now subscription for the shop $shop. My number: $phone',
  );
  String get contactLadons => t('Contacter Ladons', 'Contact Ladons');
}
