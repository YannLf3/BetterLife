# Vérifications sur appareils réels

Phases 1 à 4 : confirmées par Yann le 2026-12-24.

## iPhone
- [x] Accueil : dans Santé, « Sélectionner les rubriques » puis « Continuer », puis « Toutes les données enregistrées et futures » et « Autoriser ».
- [x] Le score s'affiche (ou « Calibration X/7 ») et le détail correspond à ce que montre Santé.
- [x] « +25 cl » ajoute l'eau dans Santé.
- [x] Ajouter le widget petit et le moyen ; un tap ouvre le détail du score.
- [x] Réglages > Exporter mes données : garder le fichier JSON hors de l'iPhone.
- [x] Réglages > Général > Actualiser en arrière-plan : activé pour BetterLife.
- [ ] Un lundi : le bilan est créé à l'ouverture. Le bas de page dit s'il vient d'Apple Intelligence ou des règles.

## Montre
- [x] Accepter l'accès à Santé au premier lancement.
- [x] Le score de l'iPhone arrive sur la montre.
- [x] Ajouter la complication (ronde puis rectangulaire) au cadran.
- [x] Faire « Reprise en douceur » : vibrations, voix, fréquence cardiaque, pause, résumé.
- [x] La séance apparaît dans l'app Forme, puis dans BetterLife > Séances > Historique.
- [x] Cocher une habitude et dicter une note : elles arrivent sur l'iPhone.

## Au bout de 7 jours
- [ ] Relancer depuis Xcode **sans supprimer l'app** : les données doivent être conservées.

## Phase 4 (nouvelle version)

Avant d'installer : **Réglages > Exporter mes données** dans l'app actuelle. La base de données change.

- [x] Au premier lancement, iPhone et montre redemandent l'accès à Santé (humeur, pleine conscience, séances) : tout accepter.
- [x] Phases de sommeil : comparer une nuit avec l'app Santé.
- [x] Noter une humeur, puis la retrouver dans Santé.
- [x] Respiration sur la montre : vibration à chaque changement de souffle, minutes dans Santé.
- [x] Séance sur l'iPhone : voix, vibrations, puis séance présente dans Santé.
- [x] Séance sur la montre : personnage fluide, échauffement, puis historique sur l'iPhone.
- [x] Widget Eau : appuyer sur « 25 cl », ouvrir l'app, vérifier qu'un seul verre est dans Santé.
- [x] Widgets de l'écran verrouillé (score rond, rectangulaire, en ligne, eau).
- [x] Siri : « Ajoute un verre d'eau dans BetterLife », « Mon score BetterLife », « Commence ma séance dans BetterLife ».

## Phase 5 (nouvelle version)

Confirmée par Yann le 2026-12-25.

Avant d'installer : **Réglages > Exporter mes données** dans l'app actuelle. La base de données change.

- [x] Au premier lancement, iPhone et montre redemandent l'accès à Santé (pas, poids, VO2 max) : tout accepter.
- [x] Réglages > Sauvegarde automatique > Choisir un dossier : un fichier `BetterLife-auto-…json` apparaît dans le dossier.
- [x] Répondre à « Ta forme réelle » sur l'iPhone, puis sur la montre (page Mental) : la réponse passe de l'un à l'autre.
- [x] Montre : lancer une séance, fermer l'app de force, la rouvrir. La séance reprend en pause. La finir, puis vérifier qu'elle n'est qu'une fois dans Santé.
- [x] Même essai sur l'iPhone.
- [x] Analyses : pas, poids et VO2 max correspondent à Santé.
- [x] Séances > Programme : choisir un objectif, ses séances s'ajoutent à la liste.
