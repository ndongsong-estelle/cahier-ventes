import 'strings.dart';

/// Textes : sales.
extension SSales on S {
  String yourReceipt(String number) =>
      t('Votre reçu $number', 'Your receipt $number');
  String receiptError(bool network) => t(
    network
        ? 'Il faut du réseau pour préparer le reçu.'
        : 'Le reçu n’a pas pu être préparé.',
    network
        ? 'You need network to prepare the receipt.'
        : 'The receipt could not be prepared.',
  );
  String get refused => t('Refusée.', 'Refused.');
  String get methodCash => t('Espèces', 'Cash');
  String get chooseCustomer => t('Choisir le client', 'Choose the customer');
  String get checkout => t('Encaisser', 'Collect payment');
  String get saleQueued => t(
    'Pas de réseau : la vente est gardée et sera envoyée dès que possible.',
    'No network: the sale is saved and will be sent as soon as possible.',
  );
  String chooseCustomerRemaining(String amount) => t(
    'Choisissez le client : il reste $amount à payer.',
    'Choose the customer: $amount is still to be paid.',
  );
  String saleLabel(String amount, String? customer) => t(
    'Vente de $amount${customer == null ? '' : ' à $customer'}',
    'Sale of $amount${customer == null ? '' : ' to $customer'}',
  );
  String get saleRecorded => t('Vente enregistrée', 'Sale recorded');
  String get saleSaved => t('Vente gardée', 'Sale saved offline');
  String receiptNumber(String number) => t('Reçu $number', 'Receipt $number');
  String changeDue(String amount) =>
      t('Monnaie à rendre : $amount', 'Change due: $amount');
  String get shareReceipt => t('Partager le reçu', 'Share receipt');
  String get viewSale => t('Voir la vente', 'View sale');
  String get totalToPay => t('Total à payer', 'Total to pay');
  String get amountReceived => t('Montant reçu', 'Amount received');
  String get fullAmount => t('Tout', 'Full amount');
  String get nothingForNow => t('Rien pour l’instant', 'Nothing for now');
  String balanceDue(String amount) =>
      t('Reste à payer : $amount', 'Balance due: $amount');
  String get paymentMethod => t('Moyen de paiement', 'Payment method');
  String get customerRequired =>
      t('Client (obligatoire)', 'Customer (required)');
  String get removeCustomer => t('Retirer le client', 'Remove the customer');
  String get notEnoughStock =>
      t('Le stock ne suffit pas.', 'Not enough stock.');
  String get customerRequiredUnpaid => t(
    'Choisissez le client : la vente n’est pas entièrement payée.',
    'Choose the customer: the sale is not fully paid.',
  );
  String get unknownProduct => t(
    'Un article de la vente n’existe plus. Retirez-le du panier.',
    'A product in this sale no longer exists. Remove it from the cart.',
  );
  String get discountTooBig =>
      t('La remise dépasse le total.', 'The discount is more than the total.');
  String get subscriptionBlocked => t(
    'Votre abonnement a expiré : les nouvelles ventes sont bloquées. Contactez Ladons.',
    'Your subscription has expired: new sales are blocked. Contact Ladons.',
  );
  String get saleRefused =>
      t('La vente a été refusée.', 'The sale was refused.');
  String get methodTransfer => t('Virement', 'Bank transfer');
  String get methodOther => t('Autre', 'Other');
  String get customerOptional =>
      t('Client (facultatif)', 'Customer (optional)');
  String get createNewProduct =>
      t('+ Créer un nouvel article', '+ Create a new product');
  String notEnough(bool out, String name, int? qty) => t(
    out ? '« $name » est en rupture.' : 'Il ne reste que $qty « $name ».',
    out ? '"$name" is out of stock.' : 'Only $qty "$name" left.',
  );
  String get fixStock => t('Corriger le stock', 'Fix stock');
  String pendingSales(int n) => t(
    n == 1 ? '1 vente en attente d’envoi' : '$n ventes en attente d’envoi',
    n == 1 ? '1 sale waiting to be sent' : '$n sales waiting to be sent',
  );
  String get noProductMatch =>
      t('Aucun article ne correspond.', 'No product matches.');
  String get searchToAdd => t(
    'Cherchez un article pour l’ajouter à la vente.',
    'Search for a product to add it to the sale.',
  );
  String get less => t('Moins', 'Less');
  String get more => t('Plus', 'More');
  String get createProduct => t('Créer un article', 'Create a product');
  String get subtotal => t('Sous-total', 'Subtotal');
  String get discount => t('Remise', 'Discount');
  String get total => t('Total', 'Total');
  String get max100 => t('Pas plus de 100 %.', 'No more than 100%.');
  String get discountValue => t('Valeur de la remise', 'Discount value');
  String get noDiscount => t('Sans remise', 'No discount');
  String get apply => t('Appliquer', 'Apply');
  String refusedOps(int n) => t(
    n == 1 ? '1 opération refusée' : '$n opérations refusées',
    n == 1 ? '1 operation refused' : '$n operations refused',
  );
  String get discountTapToAdd =>
      t('Remise (toucher pour ajouter)', 'Discount (tap to add)');
  String get addToCart => t('Ajouter au panier', 'Add to cart');
  String get sendNow => t('Renvoyer maintenant', 'Send now');
  String get fixSale => t('Corriger la vente', 'Fix the sale');
  String get discard => t('Abandonner', 'Discard');
  String get waitingToSend => t('En attente d’envoi', 'Waiting to be sent');
  String get allSent => t('Tout est envoyé.', 'Everything has been sent.');
  String opStatus(bool refused, String time) => t(
    refused ? 'Refusée' : 'En attente · $time',
    refused ? 'Refused' : 'Waiting · $time',
  );
  String get amount => t('Montant', 'Amount');
  String get cancelSale => t('Annuler la vente', 'Cancel the sale');
  String get recordPayment => t('Enregistrer un paiement', 'Record a payment');
  String paymentOp(String number, String amount) =>
      t('Paiement $number : $amount', 'Payment $number: $amount');
  String get paymentRecorded => t('Paiement enregistré.', 'Payment recorded.');
  String get paymentQueued => t(
    'Pas de réseau : le paiement sera envoyé dès que possible.',
    'No network: the payment will be sent as soon as possible.',
  );
  String get paymentRefused => t('Paiement refusé.', 'Payment refused.');
  String get sale => t('Vente', 'Sale');
  String reasonLine(String reason) => t('Motif : $reason', 'Reason: $reason');
  String customerLine(String? name, String? phone) => t(
    'Client : ${name ?? ''}${phone == null ? '' : ' · $phone'}',
    'Customer: ${name ?? ''}${phone == null ? '' : ' · $phone'}',
  );
  String get paid => t('Payé', 'Paid');
  String get remaining => t('Reste à payer', 'Balance due');
  String get payments => t('Paiements', 'Payments');
  String get refundPrefix => t('Remboursement ', 'Refund ');
  String betweenOneAnd(String amount) =>
      t('Entre 1 et $amount.', 'Between 1 and $amount.');
  String get cancelSaleQuestion => t('Annuler la vente ?', 'Cancel the sale?');
  String get cancelSaleExplain => t(
    'Le stock est remis et l’argent reçu est noté comme remboursé. La vente reste dans l’historique.',
    'The stock is put back and the money received is recorded as refunded. The sale stays in the history.',
  );
  String get keepSale => t('Garder la vente', 'Keep the sale');
  String get statusPaid => t('Payée', 'Paid');
  String get statusPartlyPaid => t('Payée en partie', 'Partly paid');
  String get statusUnpaid => t('Non payée', 'Unpaid');
  String get statusCancelled => t('Annulée', 'Cancelled');
}
