# 03 — Décisions (les "points à confirmer" du PDF, tranchés pour permettre l'autonomie)

## Produit
- Prix de vente strictement > 0. Quantités entières.
- Stock suivi à 0 : autorisé, affiché "Rupture", vente bloquée ; OWNER/MANAGER peuvent corriger le stock depuis la vente.
- Remise : montant fixe ou %. Le % est converti en FCFA arrondi à l'entier inférieur ; remise ≤ total brut.
- Annulation : OWNER/MANAGER, motif obligatoire, restaure le stock, crée les remboursements nécessaires, garde l'historique.
- Reçu de vente numéroté par magasin (R-000125). Pas de "facture fiscale" dans le MVP.
- Paiement supérieur au solde : refusé avec le montant maximal affiché.
- Prix d'achat visible et modifiable par OWNER et MANAGER seulement.
- Tableau de bord : OWNER et MANAGER voient tout le magasin ; SELLER voit uniquement ses propres ventes du jour.
- Un utilisateur peut appartenir à plusieurs magasins (store_user) ; l'interface du MVP utilise le premier, sans sélecteur.

## Compte
- Connexion = vérification du numéro à chaque nouvel appareil ; session longue (token Sanctum) ; pas de code PIN.
- Deux canaux activables indépendamment, sans nouvelle version de l'app :
  whatsapp_enabled (Reverse OTP WhatsApp) et sms_enabled (code reçu par SMS, module de reference/).
  Valeurs par défaut dans .env (OTP_WHATSAPP_ENABLED=false, OTP_SMS_ENABLED=false), modifiables à chaud depuis /admin
  (table settings, cache 60 s). L'app lit GET /api/auth/config au lancement :
  WhatsApp seul -> "Vérifier avec WhatsApp" ; SMS seul -> code par SMS ;
  les deux -> WhatsApp d'abord, lien "Pas de WhatsApp ? Recevoir un code par SMS" ;
  aucun -> mode SANS VÉRIFICATION (ci-dessous).
  Couper un canal : les demandes en cours expirent normalement, les nouvelles suivent la nouvelle configuration.
- Mode sans vérification du numéro (les deux canaux coupés) :
  * ne vérifie pas le numéro, mais protège quand même le compte : à la création, l'utilisateur choisit un code secret de
    4 chiffres (saisi deux fois, codes faibles refusés : 0000, 1234, 1111…) ; la connexion demande numéro + code secret.
    Sans ce code, n'importe qui pourrait ouvrir le magasin de quelqu'un d'autre en tapant son numéro.
  * Code stocké en bcrypt ; 5 erreurs -> blocage 15 min ; code oublié -> l'utilisateur contacte le support sur WhatsApp,
    l'admin donne un code provisoire (à changer à la connexion suivante). Réutiliser le code existant de la v4.
  * phone_verified_at reste vide ; /admin affiche "Numéro non vérifié" sur ces comptes.
  * Couper les deux canaux dans /admin demande une confirmation explicite ("Les nouveaux comptes ne seront plus vérifiés").
- Passages d'un mode à l'autre :
  * Un compte avec code secret, quand un canal est réactivé : se connecte par vérification (le code secret n'est plus
    demandé) ; à sa prochaine connexion sur un nouvel appareil, son numéro est vérifié et phone_verified_at rempli.
    L'admin peut aussi marquer un numéro comme vérifié.
  * Un compte sans code secret, quand on passe en mode sans vérification : sur l'appareil où il est déjà connecté, l'app
    lui demande une fois de choisir un code secret. S'il se connecte sur un nouvel appareil sans en avoir, il passe par
    le support (code provisoire).
- Le code secret n'existe qu'en mode sans vérification : avec un canal actif, aucune étape en plus pour l'utilisateur.
- Reverse OTP : l'app ouvre wa.me/{numéro_business}?text=SELLAM-{code}. Le webhook vérifie la signature Meta
  (X-Hub-Signature-256), compare le numéro expéditeur au numéro saisi et le code haché, puis passe à "verified".
  L'app interroge /status toutes les 2 s pendant 10 min au plus.
- Pilote "log" (développement et tests, interdit en production) : codes écrits dans laravel.log et route de simulation
  du webhook. Le Reverse OTP ne peut pas être testé de bout en bout dans le cloud : tests avec webhooks simulés.
- Le code secret de la v4 sert uniquement au mode sans vérification ; le module SMS est conservé comme canal.
- Invitation : OWNER saisit numéro + rôle ; la personne s'inscrit ou se connecte avec ce numéro et voit l'invitation à
  accepter. Invitation valable 7 jours.

## Ajouts au MVP (après analyse d'eStock)
- Marge : sur les articles qui ont un prix d'achat, le tableau de bord OWNER affiche le bénéfice brut estimé de la
  période (Σ (prix vendu − prix d'achat) × qté, prix d'achat copié dans sale_items au moment de la vente) et la part des
  ventes couverte ("calculé sur 80 % de vos ventes"). Jamais visible pour MANAGER sans autorisation du magasin, jamais pour SELLER.
- Export : OWNER exporte les ventes, paiements et dettes d'une période en CSV (séparateur ;, UTF-8 avec BOM pour Excel)
  et en PDF récapitulatif.
- Abonnement géré à la main, comme eStock : stores.plan (essai | actif | expiré) et plan_expires_at, modifiables dans
  /admin. Essai de 30 jours à la création. Expiré : bandeau "Votre abonnement a expiré" avec bouton WhatsApp vers le
  support ; consultation et encaissement des dettes toujours possibles, nouvelles ventes bloquées après 7 jours de grâce.
  Aucun paiement intégré dans le MVP.
- Collaborateur supplémentaire : limite configurable par magasin (max_members, défaut 3), modifiable dans /admin.

## Réseau
- En ligne d'abord : les écrans lisent l'API ; un cache local (Drift) affiche les dernières données quand le réseau manque.
- Ventes et paiements saisis sans réseau (ou en échec) restent dans une file locale "En attente d'envoi", visibles et
  renvoyés automatiquement avec leur UUID comme clé d'idempotence. Si le serveur refuse (stock insuffisant, etc.), la
  vente passe "Refusée" avec la raison et une action pour la corriger. Création d'article dans une vente : même file.
- Double clic : bouton désactivé pendant l'envoi + idempotence serveur.

## Ce qu'on garde de la v4
CI GitHub, signature Android, scripts d'environnement, tableau d'admin et page de confidentialité (adaptés aux nouvelles
données), copie de sécurité inutile désormais (données sur le serveur) : à retirer. Le suivi d'usage : conservé seulement
si l'audit montre qu'il s'adapte en moins d'un ticket, sinon retiré et noté.

## Prises en autonomie
(date — ticket — décision — raison)
- 2026-12-01 — S-00 — Suivi d'usage (télémétrie v4) retiré en S-14 — l'admin lit directement ventes et magasins ; l'adapter à chaque écran dépassait un ticket.
- 2026-12-01 — S-01 — Polices : instances statiques (400/500/600, Bitter 600) tirées des fichiers variables Google Fonts — rendu fiable des graisses sur Android.
- 2026-12-01 — S-01 — Icône et écran de démarrage générés en PNG dans android/ (sans flutter_launcher_icons) — pas d'accès à pub.dev en session ; remplaçables par le logo définitif sans code.
- 2026-12-01 — S-01 — namespace Android renommé aussi (cm.ladons.sellamnow) ; « une partie » (orange en v4) devient violet-2, faute d'orange dans la charte.
- 2026-12-01 — S-02 — Le statut WhatsApp vérifié remet la session une seule fois (la demande passe à "used") ; le lien wa.me contient le code, c'est l'expéditeur vérifié par Meta qui prouve le numéro.
- 2026-12-01 — S-02 — Anciennes routes /auth/otp/* et /auth/pin/reset retirées (remplacées par /auth/sms/* et le code provisoire du support) ; users.shop_name gardé nullable jusqu'à S-14.
- 2026-12-01 — S-02 — Mode sans vérification : création de compte = numéro + code secret seulement ; le nom du magasin se change ensuite (pas de formulaire long).
- 2026-12-01 — S-03 — Le vendeur (SELLER) peut créer un article depuis une vente et un client pour une vente à crédit, mais ne modifie ni prix ni stock ; MANAGER ne voit jamais la marge dans le MVP (pas de réglage magasin pour l'instant).
- 2026-12-01 — S-03 — Accepter une invitation supprime le « Mon magasin » créé automatiquement s'il est resté vide (seul membre, aucune donnée), pour que le magasin d'invitation soit le seul affiché.
- 2026-12-01 — S-03 — La limite max_members compte les membres et les invitations en attente ; supprimer le compte du propriétaire confie le magasin au plus ancien gérant (sinon au plus ancien membre).
- 2026-12-01 — S-03 — Logo et photos : disque privé « media », servis par URL signée valable 12 h.
- 2026-12-01 — S-04 — Navigation : un 4e onglet « Plus » (magasin, collaborateurs, invitations, réglages, déconnexion) en attendant la barre des maquettes (S-06/S-08/S-12).
- 2026-12-01 — S-04 — Attente WhatsApp : icône fixe plutôt qu'une animation sans fin ; le statut est relu toutes les 2 s pendant 10 min, puis « Recommencer ».
- 2026-12-01 — S-04 — Un compte qui existe sans code secret (mode sans vérification) voit un bouton « Contacter l'aide » au lieu d'un écran de création.
- 2026-12-01 — S-04 — Test des mots interdits adapté : le vocabulaire des maquettes (stock, remise, encaisser, crédit) est permis ; seuls les termes d'informaticien restent bannis.
- 2026-12-01 — S-06 — Cache hors ligne des articles : dernière liste JSON dans la table de réglages locale (pas de nouvelles tables Drift pour un simple affichage).
- 2026-12-01 — S-06 — Ajouter un article depuis l'écran Articles demande le réseau ; la file « En attente d'envoi » concerne les ventes et les articles créés pendant une vente (S-08).
- 2026-12-01 — S-06 — Sur un article existant, la quantité ne se tape pas : on passe par « Ajouter du stock », « Ajuster le stock » (motif), « Suivre le stock », « Définir le stock à zéro » ou « Ne plus suivre le stock », tous journalisés.
- 2026-12-01 — S-07 — Montant reçu supérieur au total : le serveur enregistre le total et renvoie la monnaie à rendre (« change ») ; le paiement d'une vente existante, lui, est refusé au-delà du reste.
- 2026-12-01 — S-07 — Le client d'une vente à crédit peut être créé avec la vente (UUID de l'app) : une vente saisie hors ligne n'a pas besoin d'un aller-retour de plus.
- 2026-12-01 — S-07 — La table customers est créée dès S-07 (vente à crédit) ; son API arrive en S-09. Le prix d'achat est déjà copié dans sale_items (utilisé en S-13).
- 2026-12-01 — S-07 — Une date de vente envoyée dans le futur (horloge du téléphone) est ramenée à l'heure du serveur.
- 2026-12-01 — S-08 — File « En attente d'envoi » gardée en JSON dans la table de réglages locale (le schéma Drift ne peut pas être régénéré dans cette session) ; envoyée dans l'ordre à l'ouverture de « Nouvelle vente », après chaque encaissement et par « Renvoyer maintenant » (pas de minuterie permanente).
- 2026-12-01 — S-08 — Une vente refusée par le serveur au moment d'encaisser n'est pas gardée : le panier reste pour corriger. Une vente refusée plus tard (envoi différé) propose « Corriger la vente » (retour au panier) ou « Abandonner ».
- 2026-12-01 — S-08 — Barre du bas des maquettes : bouton « + » central pour la nouvelle vente (onglets v4 Aujourd'hui / On me doit remplacés en S-10 et S-12).
- 2026-12-01 — S-08 — Le montant reçu est prérempli avec le total ; « Rien pour l'instant » = vente à crédit (client obligatoire).
- 2026-12-01 — S-09 — Dettes « régularisées » = clients ayant eu une vente à crédit (reste > 0 à la création, colonne sales.credit) et dont le solde est revenu à 0.
- 2026-12-01 — S-09 — Remboursement = POST /sales/{id}/refunds (OWNER/MANAGER, motif obligatoire) : ligne négative, au plus le montant payé ; le reste à payer de la vente remonte d'autant.
- 2026-12-01 — S-09 — Paiement de dette : l'UUID envoyé par l'app devient le group_id des lignes réparties (idempotence) ; le vendeur peut encaisser une dette.
- 2026-12-01 — S-10 — CI : un nouvel essai automatique des tests et du build APK quand le téléchargement de SQLite depuis GitHub échoue (erreur passagère « jwt:expired » vue deux fois).
- 2026-12-01 — S-10 — Barre du bas alignée sur les maquettes : Aujourd'hui (Accueil en S-12), Articles, +, Clients, Plus. L'écran v4 « On me doit » n'est plus accessible (ses tests sont retirés).
- 2026-12-01 — S-10 — « Envoyer un rappel » (écran Dettes) ouvre la liste des clients endettés qui ont un numéro ; le rappel part sur WhatsApp avec le montant et le nom du magasin.
- 2026-12-01 — S-11 — Reçu PDF généré par un petit écrivain PDF maison (app/Pdf/SimplePdf, polices standard, accents WinAnsi, logo JPEG) au lieu de dompdf : Packagist est inaccessible depuis la session, donc impossible d'ajouter la dépendance. Remplaçable par dompdf sans toucher à l'API.
- 2026-12-01 — S-11 — Pas de table invoices : le reçu est produit à la volée depuis la vente (numéro R-000125 porté par la vente) ; un logo PNG n'apparaît pas sur le reçu (JPEG seulement).
- 2026-12-01 — S-12 — L'Accueil remplace l'écran v4 « Aujourd'hui » sur le premier onglet ; les tests des écrans v4 devenus inaccessibles (Aujourd'hui, Bilan, J'ai vendu, détail v4, reçu image, suivi d'usage) sont retirés, leur code part en S-14.
- 2026-12-01 — S-12 — Périodes du tableau de bord calculées à l'heure de Douala (Africa/Douala) ; semaine du lundi au dimanche ; tendance = comparaison avec la période précédente de même durée (le mois précédent pour « Mois »).
- 2026-12-01 — S-12 — Encaissé = paiements reçus sur la période moins remboursements ; dettes = soldes restants à ce jour (pas limités à la période).
- 2026-12-01 — S-13 — Marge : la remise d'une vente est répartie sur ses lignes au prorata (arrondi inférieur) avant de retirer le prix d'achat copié ; part couverte = ventes des lignes avec prix d'achat / toutes les ventes.
- 2026-12-01 — S-13 — Abonnement expiré quand plan = « expiré » ou échéance passée ; grâce de 7 jours comptée depuis l'échéance (ou depuis le passage manuel à « expiré ») ; seules les nouvelles ventes sont bloquées.
- 2026-12-01 — S-13 — Exports : période par défaut = mois en cours (heure de Douala) ; dans l'app : « Cette semaine », « Ce mois », « Mois dernier ».
- 2026-12-01 — S-14 — Tableau d'admin refait sur les tables métier : uniquement des nombres (ventes, articles, clients, personnes, abonnement), jamais les montants ni le détail ; la purge des comptes inactifs v4 est retirée (un magasin garde son historique) et remplacée par l'effacement nocturne des demandes de vérification expirées.
- 2026-12-01 — S-14 — Les tables Drift de la v4 restent déclarées (le code généré ne peut pas être régénéré ici) mais ne sont plus utilisées ; les dépendances Flutter inutilisées (notifications, sélecteur de fichiers, archive) restent dans pubspec pour ne pas toucher au lock sans pouvoir le régénérer.
- 2026-12-01 — S-14 — Réglages v4 supprimés : « Aide sur WhatsApp », « Confidentialité », « Changer mon code secret » (si le compte en a un), « Supprimer mon compte » et la version passent dans l'onglet Plus ; le verrou à l'ouverture disparaît. Une adresse inconnue affiche « Page introuvable ».
- 2026-12-01 — S-15 — Recette : chaque point de 01 §13 renvoie à au moins un test (tableau dans PROGRESS.md) ; les scénarios manuels sur deux téléphones sont dans RECETTE.md.
- 2026-12-02 — WhatsApp — Le serveur répond sur WhatsApp au message « SELLAM-… » (vérifié, mauvais code, aucune demande pour ce numéro, trop d'essais) ; les autres messages restent sans réponse ; sans jeton d'accès, la vérification marche sans réponse.
- 2026-12-02 — Langues — Site en français (/, /confidentialite) et en anglais (/en, /en/privacy), menu déroulant de langue dans l'en-tête, liens hreflang ; pas de redirection automatique selon le navigateur (le français reste la page par défaut).
- 2026-12-02 — Logs — Journal d'utilisation JSON côté serveur (une ligne par requête API et par événement, 30 jours, sans montant ni client, numéros masqués) ; l'app remonte ses erreurs à /api/client-errors (table client_errors, 30 jours, page /admin > Erreurs de l'app). Pas de suivi écran par écran séparé : les derniers écrans voyagent avec chaque erreur (l'audit avait retiré la télémétrie v4 pour son coût).
- 2026-12-02 — Langues — App en français et en anglais : sans choix, anglais si le téléphone est en anglais, sinon français ; menu sur le premier écran (avant connexion) et dans Plus ; montants en anglais « 15,000 FCFA ». Le serveur répond dans la langue envoyée par l'app (X-App-Locale). Changer de langue reconstruit l'écran (une saisie en cours est perdue, choix rare). Exports CSV toujours séparés par « ; » (Excel réglé en français au Cameroun).
- 2026-12-02 — Sécurité — Réglages : seule une table settings absente (migrations non lancées) fait revenir aux valeurs du .env ; toute autre erreur de base remonte (la requête échoue) pour qu'une panne passagère ne coupe jamais la vérification du numéro. L'app n'affiche un message du serveur que s'il porte un code métier.
- 2026-12-04 — Vérification — Demande d'Estha : pas de démarche Meta pour le pilote. Mode sans vérification à l'inscription, puis vérification différée du numéro du propriétaire : relance dès 30 ventes du magasin, nouvelles ventes en attente à 50 (ventes datées d'avant le blocage acceptées, consultation et dettes toujours possibles), invitation de collaborateurs réservée aux numéros vérifiés. Preuve : message WhatsApp « Valider mon compte » envoyé depuis le numéro au numéro d'aide, validé à la main dans /admin. Seuils réglables (VERIFY_REMIND_AFTER, VERIFY_BLOCK_AFTER).
