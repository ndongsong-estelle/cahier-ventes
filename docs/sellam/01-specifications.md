# 01 — Spécifications (résumé fidèle de specifications_mvp_gestion_commerciale.pdf, v MVP 1.1)

## 1. Principes
Mobile first (Android courant) · vente rapide · formulaires courts, détails facultatifs repliés · tout est historisé
(ventes, paiements, remboursements, mouvements de stock) · plusieurs collaborateurs par magasin avec droits distincts ·
prévoir plusieurs magasins sans l'exposer dans l'interface du MVP.
Principe final : l'interface est légère, le backend garantit la cohérence.

## 2. Périmètre MVP
Compte (+237, Reverse OTP WhatsApp, connexion, récupération) · Magasin (créé automatiquement : nom, téléphone, adresse,
ville, logo facultatif) · Collaborateurs (invitation par téléphone, rôles OWNER / MANAGER / SELLER) · Articles · Stock
(initial, entrées, sorties, ajustements, historique, alertes) · Ventes (panier, quantités, remise fixe ou %, paiement
complet/partiel/crédit) · Clients et dettes · Reçus PDF partagés par la feuille de partage · Accueil.

## 3. Formulaire article
Visibles : Nom* · Photo (caméra ou galerie, facultative) · Prix de vente FCFA* (> 0) · Quantité en stock (facultative,
aide "Laissez vide si vous ne souhaitez pas suivre le stock").
| Saisie | État | À la vente |
| vide | NON_SUIVI (track_stock=false, quantity=NULL) | aucun contrôle ni décrément |
| 12 | SUIVI, 12 | décrément de la quantité vendue |
| 0 | SUIVI, 0 = rupture | vente bloquée par défaut |
Un champ vide ne devient jamais 0. Action "Définir le stock à zéro" pour suivre un article indisponible.
Un article suivi ne se vend pas au-delà du disponible. Ajustement avec motif par un rôle autorisé. Changement de mode de
suivi explicite et historisé ; ne jamais déduire un stock des ventes passées. Quantités entières.
"Plus de détails sur l'article" (repli) : catégorie, prix d'achat (rôles autorisés), référence/code interne,
description, seuil d'alerte (si suivi). Replier ne doit pas effacer ce qui est saisi.

## 4. Créer un article depuis Nouvelle vente
Recherche par nom ; afficher d'abord les correspondances (anti-doublon) ; si rien ne correspond, "+ Créer un nouvel article".
Formulaire léger (bottom sheet) : nom, photo facultative, prix, quantité facultative. À l'enregistrement : article créé
dans le magasin, ajouté au panier avec quantité 1 modifiable, panier existant intact. Fermer sans enregistrer : panier
intact. Créer l'article et valider la vente sont deux opérations distinctes. Stock suivi à 0 : ne pas dépasser, proposer
de corriger le stock si le rôle le permet.

## 5. Compte et magasin
Numéro +237 validé côté Flutter et Laravel. Reverse OTP WhatsApp : init, ouverture du lien WhatsApp, webhook signé,
statut, expiration 10 min. Le code n'est jamais renvoyé par l'API en production ; stocké haché ; non réutilisable.
Première inscription vérifiée : compte + magasin "Mon magasin", rôle OWNER. Un numéro existant retrouve son compte.
Le magasin modifie nom, téléphone, adresse, ville, logo sans bloquer les ventes.

## 6. Rôles
OWNER : tout, paramètres, collaborateurs, données financières. MANAGER : articles, stocks, ventes, clients, indicateurs
selon la politique du magasin. SELLER : ventes, consultation des articles et clients ; pas de paramètres sensibles.

## 7. Ventes et paiements
Vente = lignes (prix copié × quantité), remise éventuelle, client facultatif (obligatoire si pas entièrement payée),
paiements, statut calculé par le serveur.
Total ligne = prix × qté · Brut = Σ lignes · Net = brut − remise · Reste = net − paiements validés ·
PAID si reste = 0 ; PARTIALLY_PAID si payé > 0 et reste > 0 ; UNPAID si aucun paiement.
Moyens : espèces, Orange Money, MTN Mobile Money, virement, autre (enregistrés, sans intégration opérateur).

## 8. Clients et dettes
Vente comptant possible sans client. Fiche client : coordonnées, achats, paiements, solde. Remboursement partiel ou total =
nouvelle ligne de paiement. Paiement supérieur au solde refusé.

## 9. Reçus
PDF : magasin, numéro, date, client, lignes, remise, total, payé, reste. Partage par la feuille native (WhatsApp au choix).

## 10. Tableau de bord
Ventes nettes du jour, encaissé, dettes restantes, nombre de ventes, stock faible, dernières opérations. Filtres :
aujourd'hui, hier, semaine, mois, période personnalisée. CA = ventes nettes validées ; encaissé = paiements reçus sur la
période ; dettes = soldes restants. Une vente à crédit augmente ventes et créances, pas l'encaissé.

## 11. Données et API
Tables : users, otp_verifications, stores, store_user (rôle), store_invitations, categories, products, stock_movements,
customers, sales, sale_items, payments, invoices.
products : id, store_id, name, photo_path, selling_price, track_stock, stock_quantity, purchase_price, category_id, sku,
description, low_stock_threshold.
API : POST /api/auth/whatsapp/init · GET /api/auth/whatsapp/status/{id} · GET|POST /api/webhook/whatsapp · GET /api/me ·
GET|PUT /api/stores/current · GET|POST /api/products · GET|PUT /api/products/{id} · GET|POST /api/stock/movements ·
GET|POST /api/customers · GET /api/customers/{id}/balance · GET|POST /api/sales · GET /api/sales/{id} ·
POST /api/sales/{id}/payments · POST /api/sales/{id}/cancel · GET /api/invoices/{id}/pdf · GET /api/dashboard.
Clé d'idempotence sur les ventes et paiements.

## 12. Sécurité
Filtrage store_id + appartenance · recalcul serveur · vente + paiements + mouvements dans une transaction · prix copiés
dans sale_items · aucune suppression physique de vente · un seul décrément de stock par vente · webhooks vérifiés et
idempotents · fichiers contrôlés (type, taille, nom), pas d'accès public non maîtrisé · journal (qui, quand, motif) des
ajustements et annulations.

## 13. Recette (chaque point = au moins un test automatisé, et la liste sert à la recette sur téléphone)
Inscription +237, webhook, expiration OTP, reprise et connexion · magasin auto et modification · invitation et permissions
effectives · article avec et sans photo · quantité vide / zéro · "Plus de détails" sans perte · article créé depuis la
vente et ajouté au panier · panier conservé · vente multi-articles, remise fixe et % · paiement complet, partiel, crédit
avec client obligatoire · décrément unique et blocage au-delà du stock · paiement partiel puis final d'une dette,
historique · annulation avec restauration des quantités et régularisation · PDF et partage · cohérence ventes /
encaissements / dettes / tableau de bord · isolation entre magasins et rôles · doubles soumissions et erreurs réseau.

## 14. Reporté
V2 : fournisseurs, achats, dépenses, multi-magasins dans l'interface, import/export Excel, code-barres, hors ligne complet.
V3 : fidélité, comptabilité, statistiques avancées, intégrations.

## 15. Ajouts décidés après la spécification
Canaux de vérification WhatsApp et SMS activables séparément ; marge brute pour le propriétaire ; exports CSV/PDF ;
abonnement géré manuellement et limite de collaborateurs. Détail et règles : 03-decisions.md.
