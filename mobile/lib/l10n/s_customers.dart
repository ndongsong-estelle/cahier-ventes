import 'strings.dart';

/// Textes : customers.
extension SCustomers on S {
  String reminder(String name, String shop, String amount) => t(
    'Bonjour $name, c\'est $shop. Il reste $amount à régler. Merci et bonne journée !',
    'Hello $name, this is $shop. You still have $amount to pay. Thank you and have a good day!',
  );
  String get nameRequired =>
      t('Écrivez le nom du client.', 'Enter the customer name.');
  String get newCustomer => t('Nouveau client', 'New customer');
  String get customerName => t('Nom du client *', 'Customer name *');
  String get addThisCustomer => t('Ajouter ce client', 'Add this customer');
  String get searchCustomer =>
      t('Rechercher un client…', 'Search for a customer…');
  String sinceDays(int days) => t(
    days <= 0
        ? "Depuis aujourd'hui"
        : days == 1
        ? 'Depuis hier'
        : days < 7
        ? 'Depuis $days jours'
        : days < 30
        ? (days ~/ 7 == 1 ? 'Depuis 1 semaine' : 'Depuis ${days ~/ 7} semaines')
        : 'Depuis ${days ~/ 30} mois',
    days <= 0
        ? 'Since today'
        : days == 1
        ? 'Since yesterday'
        : days < 7
        ? 'For $days days'
        : days < 30
        ? (days ~/ 7 == 1 ? 'For 1 week' : 'For ${days ~/ 7} weeks')
        : (days ~/ 30 == 1 ? 'For 1 month' : 'For ${days ~/ 30} months'),
  );
  String owesLine(int balance, String amount) => t(
    balance > 0 ? 'Doit : $amount' : 'Aucun dû',
    balance > 0 ? 'Owes: $amount' : 'Nothing owed',
  );
  String saveCustomerError(bool network, String? message) => t(
    network
        ? 'Il faut du réseau pour enregistrer le client.'
        : (message ?? 'Réessayez.'),
    network
        ? 'You need network to save the customer.'
        : (message ?? 'Please try again.'),
  );
  String get editCustomer => t('Modifier le client', 'Edit the customer');
  String get enterAmountReceived =>
      t('Indiquez le montant reçu.', 'Enter the amount received.');
  String onlyOwes(String name, String amount) =>
      t('$name ne doit que $amount.', '$name only owes $amount.');
  String customerPaymentOp(String name, String amount) =>
      t('Paiement de $name : $amount', 'Payment from $name: $amount');
  String owes(String name, String amount) =>
      t('$name doit $amount.', '$name owes $amount.');
  String get whatsappReminder => t('Rappel WhatsApp', 'WhatsApp reminder');
  String get call => t('Appeler', 'Call');
  String get paymentWaiting => t(
    'Un paiement attend le réseau : il partira tout seul.',
    'A payment is waiting for network: it will be sent automatically.',
  );
  String get customer => t('Client', 'Customer');
  String paymentsWaiting(int n) =>
      t('$n paiements en attente d’envoi.', '$n payments waiting to be sent.');
  String get purchases => t('Achats', 'Purchases');
  String get noPurchases => t('Aucun achat.', 'No purchases.');
  String get noPayments => t('Aucun paiement.', 'No payments.');
  String refundLine(String amount) =>
      t('Remboursement $amount', 'Refund $amount');
  String get addCustomer => t('Ajouter un client', 'Add a customer');
  String get customerDebts => t('Dettes clients', 'Customer credit');
  String get myCustomers => t('Mes clients', 'My customers');
  String get noCustomersYet =>
      t('Aucun client pour le moment.', 'No customers yet.');
  String get filterAll => t('Toutes', 'All');
  String get sendReminder => t('Envoyer un rappel', 'Send a reminder');
  String get noDebtorPhone => t(
    'Aucun client avec dette n’a de numéro.',
    'No customer on credit has a phone number.',
  );
  String get totalOwed => t('Total dû', 'Total owed');
  String get nobodyInList =>
      t('Personne dans cette liste.', 'Nobody in this list.');
  String get reminderHint => t(
    'Vous pouvez envoyer un rappel WhatsApp à vos clients.',
    'You can send a WhatsApp reminder to your customers.',
  );
  String get filterOpen => t('En cours', 'Outstanding');
  String get filterSettled => t('Régularisées', 'Settled');
}
