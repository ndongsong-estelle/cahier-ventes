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
| S-12 | Fait | GET /dashboard (aujourd hui, hier, semaine, mois, période ; ventes nettes, nombre, encaissé, tendance, courbe, dettes restantes, clients avec dette, articles, stock faible, dernières ventes ; vue SELLER = ses ventes du jour) ; écran Accueil (carte du jour + courbe, 4 tuiles, actions rapides, dernières ventes, alertes stock, file en attente) ; 5 tests serveur (cohérence ventes / encaissé / dettes) + 5 widget tests |
| S-13 | Fait | Marge (bénéfice brut estimé + part couverte, OWNER seulement, prix d achat figé à la vente), exports CSV (BOM UTF-8, « ; ») ventes/paiements/dettes + récapitulatif PDF, abonnement (essai 30 j, expiré, 7 j de grâce, ventes bloquées, dettes encaissables), /admin : canaux avec confirmation, formule/échéance/max_members, numéro vérifié ; app : bandeau d abonnement + WhatsApp, tuile marge, écran Exporter ; 7 tests serveur + 4 widget tests |
| S-14 | Fait | Serveur : copies du cahier, suivi d usage, ancien OTP, /api/config, purge v4 retirés + migration qui supprime leurs tables et users.shop_name ; admin et pilote:resume sur les tables métier (nombres seulement) ; /confidentialite réécrite. App : écrans v4 (Aujourd hui, J ai vendu, Bilan, On me doit, Mes articles v4, reçu image, Réglages, verrou), copie, synchro, télémétrie, notifications retirés ; Plus complété ; « Page introuvable » ; tests v4 retirés |
| S-15 | Fait | Tableau de recette ci-dessous (chaque point de 01 §13 a au moins un test), backend/DEPLOY.md (webhook Meta, OTP_DRIVER, reçus PDF, stockage privé, sauvegarde media) et mobile/RELEASE.md mis à jour, docs/sellam/RECETTE.md (scénarios sur deux téléphones), résumé final |

## Recette (01 §13) : chaque point et ses tests automatisés
| Point de recette | Serveur (backend/tests/Feature) | App (mobile/test/features) |
|---|---|---|
| Inscription +237 | Auth/VerificationTest (WhatsApp, SMS), Auth/AuthTest (mode sans vérification) | account/account_test (création, WhatsApp, SMS) |
| Webhook | VerificationTest (signature, challenge, mauvais expéditeur, rejeu compté une fois) | — |
| Expiration OTP | VerificationTest (10 min WhatsApp et SMS, 5 essais) | account_test (délai dépassé, code expiré) |
| Reprise et connexion | VerificationTest (numéro existant), AuthTest (connexion, ancien téléphone déconnecté, blocage 5 erreurs) | account_test (code secret, verrouillage, 401) |
| Magasin auto et modification | AuthTest, StoreTest (modifier, logo privé) | store/store_test |
| Invitation et permissions effectives | StoreTest (invitation 7 j, limite, droits par rôle), ProductTest, SaleTest, CustomerTest (rôles) | store_test (inviter, accepter, menus), products_test (vendeur) |
| Article avec et sans photo | ProductTest (photo contrôlée, URL signée) | products/products_test |
| Quantité vide / zéro | ProductTest (3 états) | products_test (null ≠ 0) |
| « Plus de détails » sans perte | — | products_test |
| Article créé depuis la vente, ajouté au panier | ProductTest (création idempotente) | sales/new_sale_test |
| Panier conservé | — | new_sale_test (fenêtre fermée, refus serveur) |
| Vente multi-articles, remise fixe et % | SaleTest | new_sale_test (remise %) |
| Paiement complet, partiel, crédit avec client obligatoire | SaleTest | new_sale_test |
| Décrément unique, blocage au-delà du stock | SaleTest | new_sale_test (stock suivi) |
| Paiement partiel puis final d'une dette, historique | CustomerTest | customers/customers_test |
| Annulation, restauration des quantités, régularisation | SaleTest, CustomerTest (solde) | sales/receipt_share_test (annuler) |
| PDF et partage | InvoiceTest (contenu, accès) | receipt_share_test (détail et après encaissement) |
| Cohérence ventes / encaissements / dettes / tableau de bord | DashboardTest, OwnerExtrasTest (marge) | home/home_test |
| Isolation entre magasins et rôles | StoreTest, ProductTest, SaleTest, CustomerTest, DashboardTest, InvoiceTest | store_test, products_test, customers_test |
| Doubles soumissions et erreurs réseau | SaleTest, CustomerTest, ProductTest (idempotence) | new_sale_test (hors ligne, envoi unique), customers_test (paiement hors ligne), account_test (sans réseau), products_test (cache) |

## Résumé final
- Les 16 tickets S-00 → S-15 sont faits, commités un par un et poussés sur `main`.
- Tests : 109 côté serveur (Pest, Pint propre), 73 côté app (widgets + unitaires, `flutter analyze` sans erreur). Pas de Flutter dans la session cloud (SDK et pub.dev bloqués) : la CI GitHub a servi d'arbitre pour toute l'app.
- Deux soucis de CI rencontrés : téléchargement de SQLite depuis GitHub qui échoue parfois (« jwt:expired ») → nouvel essai automatique ajouté ; quelques commits « corrections CI » pour des tests de l'app.

## Après le backlog (2026-12-02)
| Sujet | Fait | Tests |
|---|---|---|
| WhatsApp : réponse automatique | Réponse au message « SELLAM-… » (vérifié, mauvais code, autre numéro, trop d'essais), dans la langue de l'app ; guide Meta pas à pas dans DEPLOY.md § 9 | VerificationTest (réponses, rejeu, panne Meta, sans jeton, langue) |
| Site bilingue | `/`, `/confidentialite` en français ; `/en`, `/en/privacy` en anglais ; menu déroulant de langue ; hreflang | SiteTest (clés identiques FR/EN, liens croisés) |
| Logs | Journal d'utilisation JSON (requêtes, vérifications), erreurs de l'app dans /admin > Erreurs de l'app, `php artisan journal:resume` ; DEPLOY.md § 10 | LoggingTest, error_reporter_test |
| App bilingue | Classe S (FR/EN côte à côte), menu de langue (premier écran et Plus), dates et montants selon la langue, en-tête X-App-Locale | l10n/language_test (traductions complètes, aucun texte en dur, petit écran) |
| Vérification différée | Inscription sans vérification ; relance à 30 ventes, nouvelles ventes en attente à 50 ; message WhatsApp « Valider mon compte » vers l'aide ; « Numéros à vérifier » dans /admin | PhoneCheckTest, verify_number_test |
| Serveur bilingue | Messages d'erreur, reçu PDF, exports, SMS, nom du magasin créé, dans la langue de l'app (lang/en.json) | LocaleTest |

## Ce qui reste à faire pour Estha
1. **Tester sur de vrais téléphones** avec `docs/sellam/RECETTE.md` (APK de test : CI > Run workflow avec `api_url`).
2. **Serveur en ligne** : suivre `backend/DEPLOY.md` (nouveau `.env`, `php artisan migrate --force` : la migration S-14 supprime les tables de la v4, sauvegarde `storage/app/media`). Garder `APP_KEY` en lieu sûr.
3. **Vérification du numéro** : créer l'app Meta WhatsApp (webhook, `WHATSAPP_APP_SECRET`, `WHATSAPP_VERIFY_TOKEN`, numéro Business) et/ou le compte SMS, puis cocher les canaux dans /admin > Réglages. Le Reverse OTP n'a été testé qu'avec des webhooks simulés.
4. **Signature** : Sellam Now a un nouvel identifiant (`cm.ladons.sellamnow`) ; refaire les secrets de l'environment `pilote` si besoin, puis « Build pilote » (`mobile/RELEASE.md`).
5. **Reçus PDF** : générés sans dompdf (Packagist inaccessible depuis la session) ; logo seulement en JPEG. Ajouter dompdf plus tard si vous voulez une mise en page plus riche.
6. **Logo et icône** : l'icône et l'écran de démarrage sont provisoires (générés) ; les remplacer par le logo définitif dans `mobile/android/app/src/main/res`.
7. **Juridique** : faire relire `/confidentialite`.
8. **Abonnements** : renseigner formule et échéance de chaque magasin dans /admin (essai de 30 jours à la création).
9. **À décider** (choix faits par défaut, voir 03-decisions.md « Prises en autonomie ») : vendeur autorisé à créer un article et un client pendant une vente ; gérant sans marge ; remise répartie au prorata pour la marge ; montant reçu supérieur = monnaie rendue.
10. **Nettoyage plus tard** : tables Drift v4 et dépendances Flutter inutilisées (notifications, sélecteur de fichiers) à retirer quand Flutter tournera chez vous (`dart run build_runner build` puis `flutter pub get`).
11. **Vérification des numéros** : laisser WhatsApp et SMS décochés dans /admin ; renseigner `SUPPORT_WHATSAPP` ; valider chaque jour les messages « Valider mon compte » dans /admin > Numéros à vérifier (DEPLOY.md § 9). L'API WhatsApp automatique reste prête pour plus tard.
12. **Anglais** : faire relire les textes anglais par un anglophone camerounais (`mobile/lib/l10n/s_*.dart`, `backend/lang/en/*.php`, `backend/lang/en.json`).

## Dernière session
2026-12-01 : backlog Sellam complet S-00 → S-15 dans une seule session cloud ; CI vérifiée après chaque ticket (APK de dev en artifact).
