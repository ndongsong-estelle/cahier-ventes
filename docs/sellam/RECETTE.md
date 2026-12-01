# Recette Sellam Now sur deux vrais téléphones

À jouer après chaque build pilote, avec le serveur en ligne (ou XAMPP + APK de test).
**Téléphone A** = propriétaire (OWNER). **Téléphone B** = collaborateur. Un troisième numéro sert de client.
Cochez chaque ligne ; notez ce qui gêne (mot pas clair, bouton trop petit, attente) dans la colonne « Remarque ».

## 0. Préparer
- /admin > Réglages : choisir le mode à tester (WhatsApp, SMS, les deux, ou aucun = code secret).
- Vider le cache de l'app ou réinstaller l'APK pour partir d'un téléphone neuf.

## 1. Compte et magasin (A)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 1.1 | Ouvrir l'app, taper son numéro (6XX XX XX XX) | Écran adapté au mode (bouton WhatsApp, code SMS, ou code secret) | | |
| 1.2 | WhatsApp : toucher « Vérifier avec WhatsApp », envoyer le message, revenir | Connecté en quelques secondes, onglet Accueil | | |
| 1.3 | SMS : attendre le code | Le code se remplit seul (ou se tape), connexion | | |
| 1.4 | Mode sans vérification : choisir un code (essayer 1234 d'abord) | 1234 refusé ; un bon code crée le compte | | |
| 1.5 | Laisser expirer (WhatsApp 10 min ou SMS) | « Le délai est dépassé » / « Ce code a expiré », Recommencer marche | | |
| 1.6 | Plus > Mon magasin : nom, téléphone, ville, logo | Enregistré ; le nom apparaît en haut de l'Accueil | | |
| 1.7 | Désinstaller, réinstaller, se reconnecter avec le même numéro | Même magasin, mêmes articles et ventes | | |

## 2. Collaborateur (A puis B)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 2.1 | A : Plus > Collaborateurs > Inviter, numéro de B, rôle Vendeur | Invitation « en attente » | | |
| 2.2 | B : se connecter avec son numéro, Plus > Invitations > Accepter | « Bienvenue chez … », l'Accueil montre « Vos ventes du jour » | | |
| 2.3 | B : vérifier Plus et un article | Pas de « Collaborateurs » ni « Exporter », pas de prix d'achat, pas de bouton « Ajuster le stock » | | |
| 2.4 | A : passer B en Gérant | B (après relance de l'app) voit le tableau du magasin, sans marge | | |

## 3. Articles et stock (A)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 3.1 | Ajouter un article avec photo, prix, quantité vide | « Stock non suivi » | | |
| 3.2 | Ajouter un article sans photo, quantité 0 | Initiales, « Rupture » | | |
| 3.3 | Ajouter un article avec quantité 10 et seuil 3 (dans « Plus de détails ») | « Stock : 10 » | | |
| 3.4 | Ouvrir « Plus de détails », taper une catégorie, replier, rouvrir | Le texte est toujours là | | |
| 3.5 | Sur l'article non suivi : « Définir le stock à zéro » | Passe en « Rupture » | | |
| 3.6 | « Ajuster le stock » sans motif, puis avec motif | Motif exigé, puis nouvelle quantité | | |

## 4. Ventes (B puis A)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 4.1 | B : « + », chercher un article, ajouter 2 articles différents, + et − | Total juste, stock affiché | | |
| 4.2 | B : chercher un nom inconnu > « + Créer un nouvel article » > enregistrer | Article ajouté au panier, le reste du panier intact | | |
| 4.3 | B : ouvrir la création d'article puis fermer sans enregistrer | Panier inchangé | | |
| 4.4 | B : remise de 10 % | Remise arrondie, total recalculé | | |
| 4.5 | B : Encaisser en espèces avec plus que le total | « Monnaie à rendre », reçu R-000001 | | |
| 4.6 | B : vente à crédit sans client | Refusée tant qu'aucun client n'est choisi ; « Nouveau client » marche | | |
| 4.7 | B : vendre plus que le stock d'un article suivi | Bloqué (« Il ne reste que … »), A voit « Corriger le stock » | | |
| 4.8 | B : mode avion, encaisser une vente | « Vente gardée », bandeau « 1 vente en attente d'envoi » | | |
| 4.9 | B : réseau revenu, ouvrir « Nouvelle vente » ou « Renvoyer maintenant » | Vente envoyée **une seule fois** (vérifier sur A) | | |
| 4.10 | A : ouvrir la vente > « Partager le reçu » > WhatsApp | PDF avec magasin, numéro, lignes, remise, total, payé, reste | | |
| 4.11 | A : « Annuler la vente » avec motif | Stock remis, vente « Annulée », remboursement visible | | |

## 5. Clients et dettes (A)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 5.1 | Clients : le client à crédit montre « Doit : … » | Montant juste | | |
| 5.2 | Fiche > Enregistrer un paiement plus grand que la dette | Refusé avec le montant maximal | | |
| 5.3 | Payer une partie, puis le reste | Historique des deux paiements, « Aucun dû » | | |
| 5.4 | Dettes clients : En cours / Régularisées / Toutes | Le client passe dans « Régularisées » | | |
| 5.5 | Rappel WhatsApp | Message prérempli avec le montant et le nom du magasin | | |

## 6. Accueil, marge, export, abonnement (A)
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 6.1 | Accueil : comparer ventes, encaissé, dettes avec les étapes 4 et 5 | Une vente à crédit compte dans les ventes et les dettes, pas dans l'encaissé | | |
| 6.2 | Filtres Hier / Semaine / Mois / Période | Chiffres cohérents | | |
| 6.3 | Article avec prix d'achat vendu | « Bénéfice brut estimé » et « calculé sur … % » (A seulement) | | |
| 6.4 | Plus > Exporter > Ventes (Excel), ouvrir dans Excel | Colonnes séparées, accents corrects | | |
| 6.5 | /admin : passer le magasin en « expiré » avec une échéance il y a 8 jours | Bandeau « Votre abonnement a expiré », vente refusée, paiement de dette accepté | | |

## 7. Réseau et doubles touches
| # | Faire | Attendu | OK | Remarque |
|---|---|---|---|---|
| 7.1 | Toucher « Encaisser » deux fois très vite | Une seule vente | | |
| 7.2 | Couper le réseau sur la fiche client et enregistrer un paiement | « Un paiement attend le réseau », envoyé ensuite une seule fois | | |
| 7.3 | Ouvrir Articles sans réseau | « Pas de réseau : voici vos derniers articles connus » | | |
