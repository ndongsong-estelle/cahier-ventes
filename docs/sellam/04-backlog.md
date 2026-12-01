# 04 — Backlog Sellam Now (suit les lots du PDF)

S-00 Audit. Lire : 01 en entier, 03, docs/archive-v4/ si besoin. D'abord déplacer docs/0*.md, docs/DECISIONS.md,
     docs/PROGRESS.md, docs/plus-tard.md vers docs/archive-v4/. Puis inventorier backend (migrations, modèles, routes,
     tests) et mobile (écrans, état, Drift, thème, CI) et écrire docs/sellam/AUDIT.md : pour chaque élément
     "réutiliser / adapter / retirer", avec le ticket qui s'en charge, et le schéma de migration de la base (nouvelles
     tables, colonnes modifiées, données de test seulement : aucune donnée de production à migrer). Aucune modification de code.
S-01 Identité. Lire : 02. Renommer en Sellam Now (label Android, applicationId cm.ladons.sellamnow, nom du paquet Dart si
     sans risque), thème et tokens, polices, icône provisoire, écran de démarrage, mention "par Ladons".
     CA : widget test du thème (couleurs, polices) ; aucune couleur codée en dur hors lib/core/theme (test grep).
S-02 Comptes et vérification (serveur). Lire : 01 §5, §11, §12 ; 03 Compte. otp_verifications, canaux whatsapp et sms
     activables (.env + table settings + GET /api/auth/config), init/status/webhook WhatsApp (challenge GET, signature,
     idempotence), envoi/vérification SMS, pilote log, expiration 10 min, hash, non-réutilisation, création compte +
     "Mon magasin" + OWNER, numéro existant retrouvé, mode sans vérification (code secret, blocage, code provisoire,
     passages d'un mode à l'autre). CA : tests des 4 configurations (aucun, WhatsApp, SMS, les deux) ; init WhatsApp
     refusé quand le canal est coupé ; webhook rejoué compté une fois ; en mode sans vérification, connexion impossible
     sans le bon code et blocage après 5 erreurs.
S-03 Magasin, rôles, invitations (serveur). Lire : 01 §5, §6 ; 03 Produit, Compte. stores, store_user, store_invitations,
     policies par rôle, filtrage store_id global. CA : tests d'isolation entre deux magasins et pour chaque rôle.
S-04 Comptes côté app. Lire : 01 §5, §6 ; 02 ; 03 Compte. Écran numéro +237, choix du parcours selon /api/auth/config
     ("Vérifier avec WhatsApp" avec attente du statut, ou code SMS avec remplissage automatique, ou les deux avec le lien
     de repli, ou numéro + code secret en mode sans vérification, avec "Code oublié ?" vers le support), demande unique du
     code secret quand le mode change, expiration et renvoi, magasin (modifier infos, logo), collaborateurs (inviter, rôle, accepter une invitation),
     menus selon le rôle. CA : widget tests avec API simulée.
S-05 Articles (serveur). Lire : 01 §3, §11, §12. products, categories, stock_movements, photo (contrôle type/taille,
     stockage privé, URL signée), règles des 3 états, ajustement avec motif, changement de mode historisé, alertes.
     CA : tests des 3 états, ajustement, journal, refus prix ≤ 0.
S-06 Articles (app). Lire : 01 §3 ; 02 ; maquettes (écran Articles). Liste avec recherche et grille photos, mention
     "Stock non suivi"/"Rupture"/seuil, formulaire court, "Plus de détails" sans perte, "Définir le stock à zéro",
     ajustement de stock. CA : widget tests (vide ≠ 0, repli sans perte, avec et sans photo).
S-07 Ventes (serveur). Lire : 01 §7, §11, §12 ; 03 Produit, Réseau. sales, sale_items, payments, calculs et statuts,
     remise fixe/%, client obligatoire si reste, transaction, décrément unique, blocage stock, idempotence, numérotation,
     annulation avec motif et contrepassation. CA : tests de chaque règle et des doubles soumissions.
S-08 Nouvelle vente (app). Lire : 01 §4, §7 ; 03 Réseau ; maquettes (Nouvelle vente). Recherche, panier (+/−), création
     d'article en bottom sheet, remise, montant reçu, moyen, client (obligatoire si reste), Encaisser, file
     "En attente d'envoi" et états Refusée. CA : widget tests (article créé et ajouté, panier intact à la fermeture,
     remise %, crédit sans client refusé, vente hors ligne puis envoyée une seule fois).
S-09 Clients et dettes (serveur). Lire : 01 §8. customers, solde, historique, paiements de dette répartis sur les ventes
     non soldées de la plus ancienne à la plus récente, remboursements, refus au-delà du solde. CA : tests.
S-10 Clients et dettes (app). Lire : 01 §8 ; maquettes (Clients, Dettes). Liste clients, fiche, Dettes (Toutes / En cours /
     Régularisées, total dû), enregistrer un paiement, rappel WhatsApp (wa.me, texte prérempli), appeler.
S-11 Reçus PDF. Lire : 01 §9 ; 02. Génération serveur (dompdf), en-tête magasin, pied "Sellam Now, par Ladons",
     accès contrôlé, partage natif depuis l'app (détail de vente et après encaissement). CA : test du contenu du PDF.
S-12 Accueil et tableau de bord. Lire : 01 §10 ; 03 Produit ; maquettes (Accueil). API /dashboard (filtres, définitions
     exactes, vue SELLER), écran Accueil (ventes du jour avec tendance, ventes, encaissé, clients avec dette, articles,
     actions rapides, dernières ventes, alertes stock). CA : tests de cohérence ventes / encaissé / dettes.
S-13 Marge, export, abonnement. Lire : 03 Ajouts au MVP. Prix d'achat copié dans sale_items, bénéfice brut et taux de
     couverture dans /dashboard (OWNER), exports CSV et PDF, plan et limite de collaborateurs dans stores, bandeau et
     blocage après grâce, réglages dans /admin (canaux de vérification avec confirmation pour tout couper, code provisoire, marquer un numéro vérifié). CA : tests de la marge, des droits
     (SELLER ne voit jamais prix d'achat ni marge), de l'export ouvert dans Excel, des règles d'expiration.
S-14 Nettoyage. Lire : AUDIT.md. Retirer ce qui est classé "à retirer" (cahier local, copie de sécurité, écrans v4),
     adapter l'admin et /confidentialite aux nouvelles données. CA : suite complète verte, aucun écran v4 accessible.
S-15 Recette et livraison. Lire : 01 §13. Vérifier que chaque point de recette a un test (tableau dans PROGRESS.md),
     tester les erreurs réseau, mettre à jour backend/DEPLOY.md (webhook Meta, OTP_DRIVER, dompdf, stockage privé) et
     mobile/RELEASE.md, écrire docs/sellam/RECETTE.md (scénarios à jouer sur deux vrais téléphones), résumé final.
