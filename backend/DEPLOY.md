# Mettre le serveur Sellam Now en ligne

Laravel 12, PHP 8.3+, MySQL ou MariaDB. Un hébergement mutualisé avec SSH et cron suffit pour le pilote.
Toutes les données des magasins (articles, ventes, clients, photos) vivent sur ce serveur : sa sauvegarde est vitale (§ 7).

## 1. Sous-domaine HTTPS

- Créez un sous-domaine, par exemple `sellam.ladons.app`, dont la **racine web pointe sur `backend/public`**
  (jamais sur `backend/`, sinon `.env` et `storage/` seraient lisibles).
- Activez un certificat HTTPS (Let's Encrypt, souvent un bouton dans le panneau de l'hébergeur).
- L'app pilote n'accepte que le HTTPS : `PILOT_API_URL` = `https://sellam.ladons.app/api`.
- Extensions PHP : `pdo_mysql`, `mbstring`, `openssl`, `iconv` (reçus PDF avec accents), `intl`, `fileinfo` (contrôle des photos), `gd` facultatif.

## 2. Code et dépendances

    git clone https://github.com/<vous>/cahier-ventes.git
    cd cahier-ventes/backend
    composer install --no-dev --optimize-autoloader
    cp .env.example .env
    php artisan key:generate

## 3. `.env`

    APP_NAME="Sellam Now"
    APP_ENV=production
    APP_DEBUG=false
    APP_URL=https://sellam.ladons.app
    APP_LOCALE=fr

    DB_CONNECTION=mysql
    DB_HOST=127.0.0.1
    DB_PORT=3306
    DB_DATABASE=sellam
    DB_USERNAME=sellam
    DB_PASSWORD=un-mot-de-passe-long

    SESSION_DRIVER=database
    SESSION_SECURE_COOKIE=true
    CACHE_STORE=database
    QUEUE_CONNECTION=sync
    LOG_STACK=daily                 # un fichier laravel-AAAA-MM-JJ.log par jour (erreurs détaillées)
    LOG_DAILY_DAYS=30
    LOG_LEVEL=info

    # Vérification du numéro (valeurs de départ ; /admin > Réglages les change à chaud)
    OTP_WHATSAPP_ENABLED=false
    OTP_SMS_ENABLED=false
    OTP_DRIVER=meta                 # "log" seulement en local : codes dans laravel.log, simulation du webhook
    WHATSAPP_BUSINESS_NUMBER=2376XXXXXXXX   # numéro WhatsApp Business qui reçoit les messages SELLAM-123456
    WHATSAPP_APP_SECRET=            # "App secret" de l'app Meta (signature X-Hub-Signature-256)
    WHATSAPP_VERIFY_TOKEN=          # jeton libre, recopié dans la configuration du webhook Meta
    WHATSAPP_ACCESS_TOKEN=          # jeton permanent d'un utilisateur système (réponse « numéro vérifié »)
    WHATSAPP_PHONE_NUMBER_ID=       # « Phone number ID » du numéro dans WhatsApp > Configuration de l'API
    SMS_DRIVER=log                  # smsto quand le compte SMS est prêt (§ 9)
    SMSTO_API_KEY=
    SMSTO_SENDER_ID=SellamNow
    ANDROID_SMS_APP_HASH=

    ADMIN_EMAIL=votre@adresse.cm
    ADMIN_PASSWORD_HASH=          # voir étape 5
    SUPPORT_WHATSAPP=+2376XXXXXXXX   # boutons « Essayer » du site, aide dans l'app, messages « Valider mon compte »
    VERIFY_REMIND_AFTER=30           # vérification différée : relance à partir de 30 ventes du magasin
    VERIFY_BLOCK_AFTER=50            # … nouvelles ventes en attente de vérification à partir de 50
    SELLAM_APK_URL=                 # lien de l'APK pilote : le site affiche « Télécharger l'app Android »

Le site de présentation est la page d'accueil (`/`) ; il n'utilise aucun CDN (polices dans `public/fonts`).

**`APP_KEY` : notez-la dans votre gestionnaire de mots de passe** et ne la régénérez jamais sur un serveur
en service (elle signe les liens des photos et les sessions de l'admin).

Avec les deux canaux à `false`, l'app est en **mode sans vérification** : numéro + code secret de 4 chiffres
(5 erreurs = blocage 15 min, code oublié = code provisoire donné depuis /admin).

## 4. Base de données

    php artisan migrate --force
    php artisan config:cache
    php artisan route:cache
    php artisan view:cache

Après chaque mise à jour du code : `git pull`, `composer install --no-dev --optimize-autoloader`,
`php artisan migrate --force`, puis les trois `cache` ci-dessus.

## 5. Compte admin (/admin)

    php artisan pilote:admin

Tapez un mot de passe de 12 caractères minimum ; la commande affiche une ligne `ADMIN_PASSWORD_HASH='...'`
à coller dans `.env` (avec les guillemets simples), puis `php artisan config:cache`.
Connexion sur `https://sellam.ladons.app/admin` avec `ADMIN_EMAIL` et ce mot de passe (5 essais par minute).
Résumé dans le terminal : `php artisan pilote:resume`.

Dans /admin : **Réglages** (canaux WhatsApp / SMS ; tout couper demande une confirmation), et sur la fiche d'un
compte : abonnement du magasin (essai / actif / expiré, échéance, nombre de personnes), code provisoire,
« Marquer le numéro comme vérifié ». Le tableau ne montre que des nombres, jamais les montants ni les clients.

## 6. Cron

Une seule ligne dans la crontab de l'hébergement :

    * * * * * cd /chemin/vers/cahier-ventes/backend && php artisan schedule:run >> /dev/null 2>&1

Elle efface chaque nuit à 3 h (Douala) les demandes de vérification expirées depuis plus d'un jour.

## 7. Sauvegarde du serveur

Deux choses à sauvegarder **chaque nuit**, et à copier hors du serveur (Google Drive, autre machine) :

1. la base : `mysqldump --single-transaction -u sellam -p sellam | gzip > sellam-$(date +%F).sql.gz`
2. les photos et logos : `tar czf media-$(date +%F).tgz -C storage/app media`

Gardez 14 jours. Testez une restauration une fois avant le pilote. Sauvegardez aussi `.env` séparément.

## 8. Fichiers privés (photos, logos) et reçus PDF

- Photos d'articles et logos : disque `media` (`storage/app/media`), **jamais** dans `public/`. L'app les affiche
  par des liens signés valables 12 h ; un lien recopié sans signature renvoie 403. Types acceptés : JPEG, PNG,
  WebP, 3 Mo au plus ; le nom du fichier est remplacé par un identifiant.
- Reçus PDF et récapitulatifs : produits à la volée par un petit générateur intégré (`app/Pdf`), sans dompdf
  (impossible de l'ajouter depuis la session de développement). Pour passer à dompdf plus tard :
  `composer require barryvdh/laravel-dompdf`, puis remplacer `ReceiptPdf::render()` ; l'API ne change pas.
  Le logo n'apparaît sur le reçu que s'il est en JPEG.

## 9. Activer la vérification du numéro (WhatsApp, SMS)

Rien à changer dans l'app : elle lit `GET /api/auth/config` au lancement. Les messages (réponse WhatsApp, SMS) partent
dans la langue choisie dans l'app (français ou anglais).

**Sans démarche Meta (recommandé pour le pilote) : vérification différée, validée à la main**

Laissez WhatsApp et SMS décochés dans /admin > Réglages. Le commerçant s'inscrit avec son numéro et un code secret.
À partir de 30 ventes, l'app lui demande de vérifier son numéro ; à 50, les nouvelles ventes sont en attente
(consultation, dettes et ventes déjà faites hors ligne restent possibles). Il touche « Vérifier sur WhatsApp » :
WhatsApp s'ouvre vers `SUPPORT_WHATSAPP` (votre WhatsApp Business habituel, sur votre téléphone) avec
« Valider mon compte Sellam Now – magasin – numéro ». Vous recevez le message, vous vérifiez que **le numéro
expéditeur est celui écrit dans le message**, puis /admin > tableau de bord > « Numéros à vérifier » > « Vérifier »
(recherche par les derniers chiffres). L'app se débloque au prochain retour dans l'app. Inviter un collaborateur
demande aussi un numéro vérifié. Rien à payer, rien à configurer chez Meta.

**WhatsApp automatique (plus tard, quand les messages deviennent trop nombreux)**

Principe : l'app ouvre WhatsApp avec « SELLAM-123456 » vers votre numéro Business ; l'utilisateur l'envoie ; Meta
transmet le message au webhook ; le serveur vérifie l'expéditeur et le code, puis répond sur WhatsApp
(« C'est bon, votre numéro est vérifié… » ou ce qu'il faut corriger). L'utilisateur n'achète rien : la réponse part
dans les 24 h qui suivent son message (conversation de service, gratuite chez Meta).

1. **Numéro** : prenez un numéro dédié (une SIM neuve). Un numéro branché sur l'API Cloud ne s'utilise plus dans
   l'app WhatsApp Business du téléphone : ne prenez donc pas le numéro du support (`SUPPORT_WHATSAPP`).
2. **Compte Meta** : business.facebook.com > créez le portefeuille « Ladons », puis faites la vérification
   d'entreprise (Paramètres > Centre de sécurité). Sans elle, la limite est basse et le nom affiché n'est pas validé.
3. **App** : developers.facebook.com > Créer une app > type « Entreprise » > ajoutez le produit **WhatsApp**.
   WhatsApp > Configuration de l'API : « Ajouter un numéro de téléphone », nom affiché « Sellam Now », validation du
   numéro par SMS. Notez le **Phone number ID** → `WHATSAPP_PHONE_NUMBER_ID`.
4. **Jeton permanent** (le jeton de la page de test expire en 24 h) : business.facebook.com > Paramètres >
   Utilisateurs système > Ajouter (rôle Admin) > Attribuer des éléments : l'app (contrôle total) et le compte
   WhatsApp > Générer un jeton, expiration « Jamais », autorisations `whatsapp_business_messaging` et
   `whatsapp_business_management` → `WHATSAPP_ACCESS_TOKEN`.
5. **Clé secrète** : developers.facebook.com > l'app > Paramètres > Général > « Clé secrète » → `WHATSAPP_APP_SECRET`
   (signature de chaque message reçu ; sans elle tout est refusé).
6. **Webhook** : WhatsApp > Configuration > Webhook > Modifier : URL `https://sellam.ladons.app/api/webhook/whatsapp`,
   jeton de vérification = la valeur choisie pour `WHATSAPP_VERIFY_TOKEN` (texte libre, long). Le `.env` doit être
   en place **avant** de cliquer « Vérifier et enregistrer » (Meta appelle l'URL en GET). Puis « Gérer » > abonnez le
   champ **messages**. Le site doit être en HTTPS avec un certificat valide.
7. **App en mode « Live »** : en haut de developers.facebook.com, passez l'app de « Développement » à « Live »
   (il faut l'URL de la politique de confidentialité : `https://sellam.ladons.app/confidentialite`). En mode
   Développement, Meta n'envoie au webhook que les messages des numéros de test.
8. **`.env`** : `OTP_DRIVER=meta`, `WHATSAPP_BUSINESS_NUMBER=2376XXXXXXXX` (sans +), `WHATSAPP_APP_SECRET`,
   `WHATSAPP_VERIFY_TOKEN`, `WHATSAPP_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID`, puis `php artisan config:cache`.
   Sans les deux derniers, la vérification marche quand même, mais sans réponse sur WhatsApp.
9. **/admin > Réglages** : cochez WhatsApp. Testez avec votre téléphone : envoyez le message, vous recevez
   « C'est bon… » et l'app se connecte seule en quelques secondes.

En cas de souci : `storage/logs/laravel.log` (signature refusée → mauvaise clé secrète ; erreur 401 de
graph.facebook.com → jeton expiré ou sans autorisation ; aucun appel → champ « messages » non abonné ou app pas
« Live »). Chaque message est compté une seule fois même si Meta le renvoie ; la demande expire au bout de 10 minutes.

**SMS (code reçu)**
1. Compte chez le fournisseur (module actuel : sms.to), clé d'API, nom d'expéditeur validé.
2. `.env` : `SMS_DRIVER=smsto`, `SMSTO_API_KEY=...`, `SMSTO_SENDER_ID=SellamNow`,
   `ANDROID_SMS_APP_HASH=` (hash de 11 caractères de l'app signée, pour le remplissage automatique), puis
   `php artisan config:cache`, et cochez SMS dans /admin > Réglages.
Les envois sont limités (5 par heure et par numéro, 10 par IP, 500 par jour en tout) pour protéger le crédit SMS.

Les deux cochés : WhatsApp d'abord, avec le lien « Pas de WhatsApp ? Recevoir un code par SMS ».

## 10. Suivre l'utilisation et les bugs

Trois sources, reliées par le même identifiant de requête (`X-Request-Id`, renvoyé dans chaque réponse de l'API) :

| Où | Quoi | Durée |
|---|---|---|
| `storage/logs/usage-AAAA-MM-JJ.log` | une ligne JSON par appel à l'API (route, statut, durée, compte, magasin, version de l'app, langue) et par événement (vérification WhatsApp/SMS, erreur remontée par l'app) | 30 jours |
| `storage/logs/laravel-AAAA-MM-JJ.log` | le détail des erreurs du serveur (pile d'appels), avec `rid`, compte et adresse | 30 jours |
| /admin > **Erreurs de l'app** | les plantages et erreurs vus sur les téléphones, regroupés (même bug = une ligne), avec la pile, l'écran et les derniers écrans visités | 30 jours |

Jamais de montant, de nom de client, de code secret ni de code de vérification ; les numéros sont masqués (`+23769****456`).

- **Résumé du jour** : `php artisan journal:resume` (ou `--jour=2026-12-01`) : comptes et magasins actifs, routes les
  plus appelées, erreurs, lenteurs, issue des vérifications WhatsApp, versions de l'app en circulation.
- **Un commerçant signale un problème** : ouvrez sa fiche dans /admin pour son identifiant, puis
  `grep '"user":12' storage/logs/usage-2026-12-02.log` pour voir ce qu'il a fait, et /admin > Erreurs de l'app.
  Une erreur de l'app donne un identifiant de requête : `grep <identifiant> storage/logs/*.log` retrouve la ligne
  du journal et l'erreur détaillée du serveur.
- Avec `jq` : `jq -c 'select(.context.status >= 500)' storage/logs/usage-*.log` (erreurs serveur),
  `jq -r '.context.route' storage/logs/usage-2026-12-02.log | sort | uniq -c | sort -rn` (usage par fonction).

## 11. Points à surveiller

- **Throttle par IP** : 10 requêtes par minute et par IP sur les routes publiques (création, connexion).
  Les réseaux mobiles camerounais partagent souvent une même IP entre beaucoup d'abonnés (CGNAT) :
  si des personnes se plaignent de ne pas pouvoir se connecter au même moment, augmentez cette limite
  dans `app/Providers/AppServiceProvider.php` (`RateLimiter::for('public', ...)`).
- Derrière un proxy ou Cloudflare, configurez les proxys de confiance (`trustProxies` dans `bootstrap/app.php`),
  sinon toutes les requêtes semblent venir de la même IP.
- Faites relire `/confidentialite` (loi camerounaise sur les données personnelles) avant le pilote.
- `OTP_DRIVER=log` est ignoré en production (la route de simulation répond 404), mais laissez `meta`.
- Abonnement : à l'échéance, 7 jours de grâce, puis les nouvelles ventes sont bloquées (consultation et dettes
  restent possibles). Renouvelez depuis la fiche du compte dans /admin.
