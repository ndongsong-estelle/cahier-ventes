# Audit de la v4 (Cahier de ventes) avant Sellam Now — S-00

Légende : **R** réutiliser tel quel · **A** adapter · **X** retirer. Colonne « Ticket » = qui s'en charge.

## Backend (Laravel 12, Sanctum, Pest)

| Élément | Verdict | Ticket | Note |
|---|---|---|---|
| Sanctum, `personal_access_tokens`, throttles `public`/`user`/`otp-*` | R | S-02 | session longue conservée |
| `users` (phone, shop_name, pin_hash, pin_is_temporary, phone_verified_at, failed_pin_attempts, locked_until, notes) | A | S-02 | `shop_name` part dans `stores` ; `pin_hash` devient nullable (code secret du mode sans vérification seulement) ; ajout `name` |
| `devices` + `DeviceRegistrar` + middleware `TouchDevice` (un téléphone à la fois) | A | S-02 | un appareil actif par compte conservé : nouvel appareil = nouvelle vérification |
| `otp_codes`, `OtpService`, `OtpTicket`, `Sms/*` (Log, SmsTo), `config/otp.php` | A | S-02 | devient le canal SMS de `otp_verifications` ; pilote `log` conservé |
| `PhoneNumber`, `WeakPin`, `ApiError` | R | S-02 | +2376XXXXXXXX déjà validé |
| `AuthController` (check, register, login, resetPin, changePin, verrouillage 5/15 min) | A | S-02 | sert le mode sans vérification ; le reste passe par `VerificationController` |
| `MeController` (show, update, destroy) + `AccountDeleter` | A | S-02/S-03 | `/me` renvoie magasin + rôle ; suppression d'un OWNER = magasin archivé |
| `ConfigController` (`/api/config`) | A | S-02 | remplacé par `GET /api/auth/config` (public) |
| `backups`, `BackupController`, `BackupStore`, `EncryptBackups`, disque `backups` | X | S-14 | données désormais sur le serveur |
| Télémétrie (`events`, `answers`, `errors`, `questions`, `Whitelist`, `TelemetryController`, `config/telemetry.php`) | X | S-14 | le tableau d'admin lira directement ventes et magasins ; adapter la liste blanche à chaque écran coûterait plus d'un ticket |
| `AdminController`, vues admin, `AdminOnly`, `pilote:admin` (AdminHash) | A | S-13/S-14 | réglages des canaux, abonnement, max_members, code provisoire, numéro vérifié |
| `DashboardStats` (stats télémétrie) | A | S-14 | compte magasins, ventes, actifs depuis les tables métier |
| `PiloteResume` | A | S-14 | même source que DashboardStats |
| `PurgeInactive` | A | S-14 | ne purge plus : un magasin a des ventes ; devient sans objet → retiré si inutile |
| `/confidentialite` | A | S-14 | nouvelles données (articles, clients, ventes, photos) |
| `AddServerTime` | R | — | utile au cache local |
| CI backend (pint + tests) | R | — | |

## Mobile (Flutter, Riverpod, Drift, go_router, Dio)

| Élément | Verdict | Ticket | Note |
|---|---|---|---|
| CI app (analyze, test, APK, pilote signé), `android/key.properties`, flavors dev/pilote | R | S-01 | applicationId → `cm.ladons.sellamnow` |
| `core/theme/app_theme.dart` | A | S-01 | tokens Ladons, Instrument Sans / Bitter |
| `core/format` (formatFcfa, dates) | A | S-01 | affichage « 15 000 FCFA » |
| `core/api/api_client.dart` (Dio, 401 global, X-Server-Time) | R | S-04 | |
| `core/auth` (token_store, session, auth_api, weak_pin, pin_lock) | A | S-04 | session = user + magasin + rôle ; pin_lock (verrou à l'ouverture) retiré avec Réglages v4 |
| `features/account` (phone, create, pin_login, otp, new_pin) | A | S-04 | parcours selon `/api/auth/config` |
| `core/router` (3 onglets + Réglages) | A | S-04/S-06 | Accueil, Ventes, + central, Articles, Plus (maquettes) |
| `core/db` Drift (Settings, People, Articles, Sales, SaleArticles, Payments, Outbox), `ledger_*`, `domain/ledger.dart` | A | S-06/S-08 | devient un cache local + file « En attente d'envoi » ; le calcul passe au serveur. `Settings` et `Outbox` réutilisés |
| `core/photos/photo_service.dart` (compression) | R | S-06 | |
| `core/ui` (amount_pad, sale_tile, pay_dialog, contact, share) | A | S-08/S-10 | `contact`/`share` réutilisés (WhatsApp, appel, feuille de partage) |
| `features/today`, `bilan` | X | S-14 | remplacés par Accueil (S-12) |
| `features/sell`, `sale` | A→X | S-08/S-14 | nouvelle vente panier ; v4 retirée en S-14 |
| `features/articles` | A | S-06 | |
| `features/debts` (remind WhatsApp) | A | S-10 | `remind.dart` réutilisé |
| `features/receipt` (image) | X | S-11/S-14 | remplacé par PDF serveur |
| `core/backup` (copie auto, manuelle .cahier), `sync_runner` | X | S-14 | |
| `core/telemetry`, `today/questions.dart` | X | S-14 | voir backend |
| `core/notifications/weekly_notification.dart` | X | S-14 | bilan du dimanche v4 |
| `features/settings` | A | S-04/S-14 | devient « Plus » : magasin, collaborateurs, compte, à propos |

## Schéma de la base (cible)

Aucune donnée de production à migrer (seules des données de test existent) : on **ajoute** des migrations datées
`2026_12_*`, sans réécrire les anciennes. Les tables v4 retirées sont supprimées par une migration en S-14.

| Table | Changement | Ticket |
|---|---|---|
| users | + `name` nullable, `pin_hash` nullable, − `shop_name` (déplacé) | S-02 |
| otp_verifications | nouvelle : uuid, phone, channel (whatsapp/sms), code_hash, status (pending/verified/expired/used), wa_message_id, attempts, expires_at, verified_at | S-02 |
| settings | nouvelle : key, value (whatsapp_enabled, sms_enabled) | S-02 |
| stores | nouvelle : name, phone, address, city, logo_path, plan (essai/actif/expiré), plan_expires_at, max_members, receipt_seq | S-02/S-13 |
| store_user | nouvelle : store_id, user_id, role (OWNER/MANAGER/SELLER) | S-02/S-03 |
| store_invitations | nouvelle : store_id, phone, role, invited_by, expires_at, accepted_at | S-03 |
| categories | nouvelle : store_id, name | S-05 |
| products | nouvelle (UUID) : colonnes de 01 §11 + archived_at | S-05 |
| stock_movements | nouvelle : product_id, store_id, type (initial/in/out/adjust/sale/cancel/mode), quantity (signée), reason, user_id, sale_id | S-05 |
| customers | nouvelle (UUID) : store_id, name, phone, note | S-09 |
| sales | nouvelle (UUID) : store_id, number, customer_id, user_id, gross, discount_type/value, discount, net, status, cancelled_at/by/reason | S-07 |
| sale_items | nouvelle : sale_id, product_id, name, unit_price, purchase_price, quantity, total | S-07/S-13 |
| payments | nouvelle (UUID) : sale_id, store_id, customer_id, amount (signé : remboursement < 0), method, user_id | S-07 |
| devices | conservée | — |
| otp_codes, backups, events, answers, errors, questions | supprimées | S-14 |

`invoices` (01 §11) : pas de table ; le reçu est généré à la volée depuis la vente (numéro R-000125 stocké sur `sales`).
