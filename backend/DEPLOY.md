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

    # Vérification du numéro (valeurs de départ ; /admin > Réglages les change à chaud)
    OTP_WHATSAPP_ENABLED=false
    OTP_SMS_ENABLED=false
    OTP_DRIVER=meta                 # "log" seulement en local : codes dans laravel.log, simulation du webhook
    WHATSAPP_BUSINESS_NUMBER=2376XXXXXXXX   # numéro WhatsApp Business qui reçoit les messages SELLAM-123456
    WHATSAPP_APP_SECRET=            # "App secret" de l'app Meta (signature X-Hub-Signature-256)
    WHATSAPP_VERIFY_TOKEN=          # jeton libre, recopié dans la configuration du webhook Meta
    SMS_DRIVER=log                  # smsto quand le compte SMS est prêt (§ 9)
    SMSTO_API_KEY=
    SMSTO_SENDER_ID=SellamNow
    ANDROID_SMS_APP_HASH=

    ADMIN_EMAIL=votre@adresse.cm
    ADMIN_PASSWORD_HASH=          # voir étape 5
    SUPPORT_WHATSAPP=+2376XXXXXXXX   # boutons « Essayer » du site et aide dans l'app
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

Rien à changer dans l'app : elle lit `GET /api/auth/config` au lancement.

**WhatsApp (message envoyé par l'utilisateur)**
1. Créez une app sur developers.facebook.com, produit **WhatsApp**, avec votre numéro WhatsApp Business.
2. Webhook : URL `https://sellam.ladons.app/api/webhook/whatsapp`, jeton de vérification = `WHATSAPP_VERIFY_TOKEN`,
   abonnez le champ **messages**. Meta appelle d'abord l'URL en GET (le serveur renvoie le challenge).
3. `.env` : `WHATSAPP_BUSINESS_NUMBER`, `WHATSAPP_APP_SECRET`, `OTP_DRIVER=meta`, puis `php artisan config:cache`.
4. /admin > Réglages : cochez WhatsApp. Testez avec votre numéro : l'app ouvre WhatsApp avec « SELLAM-123456 »,
   vous l'envoyez, l'app se connecte seule en quelques secondes. Chaque message est signé (refusé sinon) et compté
   une seule fois même si Meta le renvoie ; la demande expire au bout de 10 minutes.

**SMS (code reçu)**
1. Compte chez le fournisseur (module actuel : sms.to), clé d'API, nom d'expéditeur validé.
2. `.env` : `SMS_DRIVER=smsto`, `SMSTO_API_KEY=...`, `SMSTO_SENDER_ID=SellamNow`,
   `ANDROID_SMS_APP_HASH=` (hash de 11 caractères de l'app signée, pour le remplissage automatique), puis
   `php artisan config:cache`, et cochez SMS dans /admin > Réglages.
Les envois sont limités (5 par heure et par numéro, 10 par IP, 500 par jour en tout) pour protéger le crédit SMS.

Les deux cochés : WhatsApp d'abord, avec le lien « Pas de WhatsApp ? Recevoir un code par SMS ».

## 10. Points à surveiller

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
