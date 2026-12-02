import 'strings.dart';

/// Textes : store.
extension SStore on S {
  String get roleOwner => t('Propriétaire', 'Owner');
  String get roleManager => t('Gérant', 'Manager');
  String get roleSeller => t('Vendeur', 'Sales assistant');
  String welcomeTo(String shop) =>
      t('Bienvenue chez $shop !', 'Welcome to $shop!');
  String get invitations => t('Invitations', 'Invitations');
  String get noInvitations =>
      t('Aucune invitation pour le moment.', 'No invitations for now.');
  String invitesYouAs(String shop, String role) =>
      t('$shop vous invite comme $role.', '$shop invites you as $role.');
  String get decline => t('Refuser', 'Decline');
  String get accept => t('Accepter', 'Accept');
  String get inviteMember =>
      t('Inviter un collaborateur', 'Invite a team member');
  String get removeFromShop => t('Retirer du magasin', 'Remove from the shop');
  String get team => t('Collaborateurs', 'Team');
  String get sentInvitations => t('Invitations envoyées', 'Invitations sent');
  String rolePending(String role) => t('$role · en attente', '$role · pending');
  String maxMembers(int n) => t(
    'Votre abonnement permet $n personnes au plus.',
    'Your subscription allows up to $n people.',
  );
  String get invite => t('Inviter', 'Invite');
  String get number => t('Numéro', 'Number');
  String get shopNameRequired =>
      t('Écrivez le nom du magasin.', 'Enter the shop name.');
  String get shopSaved => t('Magasin enregistré.', 'Shop saved.');
  String get addLogo => t('Ajouter un logo', 'Add a logo');
  String get shopName => t('Nom du magasin', 'Shop name');
  String get address => t('Adresse', 'Address');
  String get town => t('Ville', 'Town');
  String get ownerOnlyShop => t(
    'Seul le propriétaire peut modifier le magasin.',
    'Only the owner can edit the shop.',
  );
  String get changeLogo => t('Changer le logo', 'Change the logo');
}
