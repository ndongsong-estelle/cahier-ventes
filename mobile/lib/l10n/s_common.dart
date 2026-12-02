import 'strings.dart';

/// Textes : common.
extension SCommon on S {
  String get retry => t('Réessayer', 'Try again');
  String pinDigits(int n) => t('$n chiffres sur 4', '$n of 4 digits');
  String get erase => t('Effacer', 'Delete');
  String get continueLabel => t('Continuer', 'Continue');
  String get startAgain => t('Recommencer', 'Start again');
  String get tabHome => t('Accueil', 'Home');
  String get tabProducts => t('Articles', 'Products');
  String get tabCustomers => t('Clients', 'Customers');
  String get tabMore => t('Plus', 'More');
  String get newSale => t('Nouvelle vente', 'New sale');
  String get pageNotFound => t('Page introuvable', 'Page not found');
  String get backHome => t('Revenir à l\'accueil', 'Back to home');
  String numberOf(String name) => t('Numéro de $name', '$name\'s number');
  String get cancel => t('Annuler', 'Cancel');
  String get keep => t('Garder', 'Save');
  String get byLadons => t('par Ladons', 'by Ladons');
  String get myShop => t('Mon magasin', 'My shop');
  String get close => t('Fermer', 'Close');
  String get save => t('Enregistrer', 'Save');
  String get phone => t('Téléphone', 'Phone');
  String get add => t('Ajouter', 'Add');
  String get edit => t('Modifier', 'Edit');
  String get delete => t('Supprimer', 'Delete');
}
