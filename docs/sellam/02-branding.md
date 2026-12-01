# 02 — Branding : Sellam Now, par Ladons

Nom affiché : "Sellam Now". Mention de marque : "par Ladons" (écran de démarrage, À propos, pied du reçu PDF).
Pas de nouvelle charte : on applique les tokens Ladons (repris du site ladons.app) à la structure des maquettes
(docs/sellam/maquettes.png). Les maquettes donnent la hiérarchie et les composants ; leurs couleurs violettes
sont remplacées par les tokens ci-dessous. Le nom "MonCommerce" des maquettes est remplacé par "Sellam Now".

## Couleurs (lib/core/theme, seul endroit où elles sont définies)
navy      #0E1A4F  barres d'en-tête, titres, texte fort, fond de l'écran de démarrage
violet    #4A22B8  actions principales (Nouvelle vente, Encaisser, Ajouter…), onglet actif, bouton + central
violet-2  #7B5CF0  états survolés/pressés, graphique, puces
coral     #FF4F45  dettes, "Doit", alertes de stock, erreurs ; jamais pour un bouton d'action normal
coral-d   #E8392F  coral pressé
success   #1B873F  payé, encaissé, "Aucun dû" (couleur fonctionnelle, hors charte, conservée pour la lisibilité)
text      #2E3354 · muted #646985 · line #E6E4EF
bg        #FFFFFF · tint #F7F5FF (fonds de cartes secondaires, champs de recherche) · tint-coral #FFF5F3 (carte dettes)
Contraste AA minimum ; vérifier coral sur blanc pour le texte (utiliser coral-d pour les petits textes).

## Typographie
UI : Instrument Sans (400, 500, 600). Titres d'écran et gros montants : Bitter 600.
Polices embarquées dans mobile/assets/fonts (licence OFL), téléchargées depuis raw.githubusercontent.com/google/fonts
(dossiers ofl/instrumentsans et ofl/bitter) ; si le téléchargement échoue, police système et noter dans PROGRESS.md.
Tailles : texte 16 sp minimum, montants clés 28-40 sp, boutons principaux 52 dp de haut minimum.

## Formes
Rayon 12 dp (cartes), 8 dp (boutons, champs). Ombres très légères. Icônes linéaires (Material Symbols Rounded).

## Icône et démarrage
Icône provisoire dérivée du symbole Ladons (docs/sellam/brand/ladons-symbole.svg) : carré arrondi blanc, lettre "S" en
violet #4A22B8 à la place du "L", point coral #FF4F45 en bas à droite. Générée avec flutter_launcher_icons (adaptive icon).
Démarrage : fond navy, "Sellam Now" en blanc + point coral, "par Ladons" en muted.
Le logo définitif pourra remplacer ces fichiers sans toucher au code.

## Voix
Français simple, vouvoiement, phrases courtes, verbes d'action ("Encaisser", "Ajouter un article").
Slogan d'accueil possible : "Vos ventes, sans tracas." (écho à "Point final à vos tracas.").
