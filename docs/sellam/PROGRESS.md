# Avancement Sellam Now

| Ticket | Statut | Notes |
|---|---|---|
| S-00 | Fait | docs v4 archivées ; AUDIT.md (réutiliser / adapter / retirer + schéma cible). Session cloud : PHP OK, Flutter impossible (Dart SDK et pub.dev bloqués par le proxy) : la CI est l'arbitre des tests mobiles |
| S-01 | Fait | Sellam Now (label, cm.ladons.sellamnow, paquet Dart sellam_now), tokens Ladons, Instrument Sans + Bitter, icône provisoire, démarrage navy « par Ladons », montants « 15 000 FCFA » ; test du thème + test grep des couleurs |
| S-02 | Fait | otp_verifications, settings (cache 60 s), stores + store_user, GET /auth/config, WhatsApp init/status/webhook (challenge, signature, idempotence), simulation (pilote log), SMS send/verify, mode sans vérification et passages ; 33 tests auth (4 configurations, rejeu, expiration, blocage) |
| S-03 | Fait | store_invitations (7 jours), middleware store (magasin courant + permission), filtre global BelongsToStore, rôles OWNER/MANAGER/SELLER, modifier le magasin + logo privé (URL signée), collaborateurs, max_members ; 11 tests (isolation, droits par rôle) |
| S-04 | Fait | Numéro +237 puis parcours selon /auth/config (WhatsApp avec attente du statut, SMS avec remplissage auto et renvoi, les deux avec repli, ou code secret + « Code oublié ? » vers l aide), code secret demandé une fois, onglet Plus : Mon magasin (infos, logo), Collaborateurs (inviter, rôle, retirer), Invitations ; widget tests avec API simulée |
| S-05 | Fait | categories, products (UUID de l app, idempotent), stock_movements (journal immuable), 3 états (vide ≠ 0), ajustement avec motif, entrée/sortie, changement de mode historisé, alertes rupture/seuil, photo privée + URL signée, prix d achat réservé OWNER/MANAGER ; 12 tests |
| S-06 | Fait | Onglet Articles : recherche (serveur), grille photo/initiales, prix, « Stock non suivi » / « Rupture » / « Stock faible », cache hors ligne ; formulaire court + « Plus de détails » repliable sans perte (catégorie, prix d achat selon rôle, référence, description, seuil) ; photo envoyée après création ; ajustements de stock ; 10 widget tests |
| S-07 | Fait | customers, sales (numéro R-000001 par magasin), sale_items (prix et prix d achat copiés), payments (remboursement = ligne négative) ; remise fixe/% arrondie, client obligatoire s il reste, transaction, décrément unique, blocage au-delà du stock, idempotence ventes et paiements, annulation avec motif + stock restauré + remboursement ; SELLER ne voit que ses ventes ; 9 tests. (Une partie du code serveur est partie par erreur dans le commit S-06.) |
| S-08 | Fait | Nouvelle vente : recherche (correspondances d abord), panier +/−, blocage au stock disponible avec « Corriger le stock », création d article en fenêtre (panier intact), remise fixe/% , Encaisser (montant reçu, monnaie, moyen, client obligatoire si reste, nouveau client), file « En attente d envoi » (UUID, envoi unique, Refusée + Corriger/Abandonner), « + » central ; 8 widget tests |
| S-09 | Fait | /customers (recherche, création idempotente, modification), fiche (achats, paiements, solde calculé), /balance, paiement de dette réparti du plus ancien au plus récent et refusé au-delà du solde, remboursement (ligne négative), /debts (toutes/en cours/régularisées, total dû) ; 7 tests |
| S-10 | Fait | Onglet Clients (recherche, « Doit » / « Aucun dû », ajouter), fiche (solde, depuis, achats, paiements, modifier selon rôle), paiement de dette par la file d envoi (refus au-delà du solde), rappel WhatsApp prérempli, appel ; Dettes (Toutes / En cours / Régularisées, total dû, rappel) ; 8 tests |
| S-11 | Fait | GET /invoices/{id}/pdf (en-tête magasin + logo JPEG, numéro, date, client, lignes, remise, total, payé, reste, « Sellam Now, par Ladons »), accès contrôlé ; app : écran détail de vente (paiement, annulation avec motif), partage natif du PDF depuis le détail et après encaissement ; 2 tests serveur + 4 widget tests |

## Ce qui reste à faire pour Estha

## Dernière session
