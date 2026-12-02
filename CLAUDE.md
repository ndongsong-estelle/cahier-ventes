# Sellam Now — règles pour Claude Code

Sellam Now est une app mobile de gestion commerciale pour petits commerçants camerounais, éditée par Ladons.
Elle remplace le cahier de ventes : articles, stock, ventes, clients et dettes, reçus PDF, tableau de bord,
plusieurs collaborateurs par magasin. Le dépôt contient déjà une première app ("Cahier de ventes", v4) :
on la fait évoluer, on ne repart pas de zéro.

mobile/ = Flutter · backend/ = Laravel (API REST + MySQL) · docs/sellam/ = source de vérité.
docs/archive-v4/ = ancienne spécification, à ne pas suivre (lecture seulement si l'audit en a besoin).

## Ordre de lecture
1. docs/sellam/04-backlog.md (le ticket en cours) ; 2. les sections que ce ticket indique dans
01-specifications.md, 02-branding.md, 03-decisions.md. Rien d'autre.

## Méthode
1. Tickets dans l'ordre, un ticket = un commit "S-XX: titre" + push sur main, puis vérifier la CI (gh api) et corriger si rouge.
2. Jamais de question. Un point non couvert : option la plus simple pour le commerçant, une ligne dans
   docs/sellam/03-decisions.md (section "Prises en autonomie"), continuer. Blocage humain : mock ou config,
   noter dans PROGRESS.md "Ce qui reste à faire pour Estha", continuer.
3. Réutiliser avant de réécrire. Supprimer du code seulement si l'audit (S-00) l'a classé "à retirer".
4. Fini = critères testés, tests ciblés puis suite complète au vert (`php artisan test --compact`, `flutter test -r compact`),
   `flutter analyze` sans erreur, Pint. Jamais de donnée statique, de bouton inactif ou de sauvegarde simulée dans un
   écran déclaré fini.
5. PROGRESS.md : une ligne par ticket. Ne pas lire vendor/, build/, .dart_tool/, *.g.dart.

## Invariants
- Le serveur fait foi : prix, remises, totaux, soldes, statuts et stocks sont recalculés par Laravel.
- Montants en entiers FCFA (XAF), affichés "15 000 FCFA". Jamais de float.
- Toute donnée métier est filtrée par store_id ET par l'appartenance de l'utilisateur au magasin, avec contrôle du rôle.
- Ventes, paiements, mouvements de stock : jamais supprimés ni écrasés ; annulation et remboursement = opérations inverses.
- Stock : track_stock=false et stock_quantity=NULL (non suivi) ≠ track_stock=true et stock_quantity=0 (rupture).
- Identifiants UUID générés par l'app pour articles, clients, ventes, paiements (idempotence des envois).
- Interface en français (par défaut) et en anglais, vouvoiement en français, vocabulaire du commerce en anglais
  (shop, product, stock, sale, discount, cost price, profit, customer credit, collected, receipt) ; aucun texte en dur hors
  des fichiers de traduction ; couleurs et polices de 02-branding.md uniquement.
