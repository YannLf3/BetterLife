# BetterLife : suivi d'avancement

> **Pour reprendre dans une nouvelle session Claude Code :** « Lis docs/AVANCEMENT.md puis docs/BetterLife-SPEC.md et reprends là où on s'est arrêtés. »
> Ce fichier est mis à jour à la fin de chaque tâche.

## Où on en est

- **Phase actuelle :** Phase 5, ce qui manquait pour un usage dans la durée. Phases 1 à 4 testées sur appareils par Yann.
- **Prochaine action :** Yann installe la nouvelle version (export JSON avant) et suit la partie « Phase 5 » de `docs/VERIFICATIONS.md`.
- **GitHub :** https://github.com/YannLf3/BetterLife (public, MIT). Commits + push sur `main` au fil des étapes (accord de Yann, 2026-12-24).

## Tableau de bord

| Phase | Module | Statut |
|---|---|---|
| 0 | Mise en place Xcode, cibles, capabilities, package, 1er build | ✅ fait |
| 1 | M1 Score | ✅ testé par Yann sur ses appareils |
| 1 | M2 Complication + widget | ✅ testé par Yann sur ses appareils |
| 1 | M3 Analyses + export | ✅ testé par Yann sur ses appareils |
| 1 | M4 Bilan hebdo | ✅ testé par Yann sur ses appareils |
| 2 | M5 à M9 | ✅ testé par Yann sur ses appareils |
| 3 | M10 Badges | ✅ testé par Yann sur ses appareils |
| 4 | Lots 1 à 6 (`PHASE4-PLAN.md`) | ✅ testés par Yann sur ses appareils |
| 5 | Durée : sauvegarde, score qui apprend, conclusions, cycles, reprise de séance, mesures physiques, confidentialité | 🟢 codé, à vérifier sur appareil |

## Décisions et choix (avec raison)

| Date | Décision | Pourquoi |
|---|---|---|
| 2026-12-21 | Pas de fiches `LEARNING-*.md` (déroge à la spec §10.1) | Yann veut l'app vite, pas apprendre Swift |
| 2026-12-21 | Organisation ID `com.yannleflohic`, App Group `group.com.yannleflohic.BetterLife` | Identifiants stables (compte gratuit : éviter de les changer) |
| 2026-12-21 | Les 2 widgets sont créés dès la Phase 0 | Regrouper tous les clics Xcode en une fois |
| 2026-12-21 | Le package `BetterLifeKit` est créé sur le disque par Claude, Yann l'ajoute dans Xcode (« Add Local… ») | Moins de manipulations dans Xcode |
| 2026-12-21 | Dépôt destiné à être **public** sur GitHub, licence **MIT**, `.gitignore` exclut réglages Xcode perso et tout export de données santé | Demande de Yann |
| 2026-12-21 | E-mail des commits = adresse noreply GitHub (config locale du dépôt) | Ne pas exposer l'e-mail perso dans l'historique public |
| 2026-12-21 | Git géré par Claude à la racine `BetterLife-appleWatch/` (case Git d'Xcode décochée) | Un seul dépôt avec docs + code |
| 2026-12-24 | Toute l'app (M1 à M10) codée d'une traite, style natif sobre | Choix de Yann |
| 2026-12-24 | Charge d'entraînement « pas encore évaluée » tant qu'on n'a pas bougé 2 des 3 semaines précédentes | En reprise de zéro, le ratio 7 j / 28 j monte à 4 et punirait les premières séances |
| 2026-12-24 | Pas de score total pendant la calibration (< 7 jours de données) | Un chiffre sans base personnelle serait trompeur |
| 2026-12-24 | Réglages en JSON (App Group), bibliothèque d'exercices dans le code, au lieu de modèles SwiftData | Plus simple, et lisible par toutes les cibles |
| 2026-12-24 | Un seul ressenti (1 à 5) par séance, reps modifiables par étape | Saisie rapide sur la montre |
| 2026-12-24 | Rappels d'eau programmés à dates précises, recalculés à chaque mise à jour | Une notification locale ne peut pas vérifier l'objectif au moment de sonner |
| 2026-12-24 | Le bouton eau du widget dépose le verre dans l'App Group, l'app l'écrit dans Santé à son prochain réveil | Le widget n'a pas l'autorisation HealthKit, et aucun verre n'est perdu ni compté deux fois |
| 2026-12-24 | Pas de mode arrière-plan pour les séances sur iPhone, l'écran reste allumé | `workout-processing` sur iPhone risque un refus App Store |
| 2026-12-24 | Historique lu sur 400 jours | Tendances 6 mois et 1 an |
| 2026-12-24 | Sauvegarde automatique par dossier choisi, sans les mesures lues dans Santé | Compte gratuit : pas de CloudKit. Règle Apple 5.1.3 : pas de données de santé personnelles dans iCloud |
| 2026-12-24 | De nouveaux poids ne sont proposés qu'à partir de 21 réponses, et s'ils se vérifient sur des jours non utilisés pour les choisir | Éviter de « trouver » un réglage dû au hasard |
| 2026-12-24 | Une conclusion demande 12 jours de chaque côté et un écart très net | Une douzaine de comparaisons sont faites à la fois : un seuil classique donnerait de fausses conclusions |
| 2026-12-24 | Séance coupée depuis moins de 30 min : reprise en pause. Au-delà : close avec ce qui a été fait | Ne rien perdre, sans gonfler la durée |

## Journal

### 2026-12-21 · Session 1
- Spec lue en entier.
- Constat : Xcode **non installé** sur le Mac (seulement les Command Line Tools).
- Créé `docs/PHASE0-GUIDE.md` (guide clic par clic, 7 étapes).
- Créé `docs/PHASE1-PLAN.md` (plan Phase 1, choix techniques, risques).
- Créé ce fichier.
- Étape 1 vérifiée : Xcode 27.3 (27C47) actif, SDK iOS 27.3 et watchOS 27.3 installés.
- Étapes 2-3 faites par Yann. Projet créé par erreur dans `Documents/Marge/` : déplacé dans `BetterLife-appleWatch/BetterLife/`, dépôt Git auto d'Xcode supprimé.
- Note : Xcode 27 crée la liste rapide « New Project » → passer par **Choose Template…** ; le projet est au nouveau format `project.xcproj`.
- Dépôt Git initialisé à la racine + `.gitignore`, `LICENSE` (MIT), `README.md`. Premier commit.
- Dépôt public créé et poussé : https://github.com/YannLf3/BetterLife. Licence MIT détectée, secret scanning + push protection actifs, wiki désactivé.
- Étapes 4-5 faites par Yann. Vérifié dans les `.entitlements` : HealthKit (+ background delivery sur iOS) et App Group `group.com.yannleflohic.BetterLife` sur les 4 cibles. Cibles widgets nommées `BetterLifeWidgetsExtension` / `BetterLifeWatchWidgetsExtension`.
- Avertissement « Your team has no devices… » = normal avec compte gratuit, disparaît une fois l'iPhone branché et choisi comme destination (schéma **BetterLife** + **iPhone de Yann**).
- Créé `Packages/BetterLifeKit` (swift-tools 6.2, iOS/watchOS 27, macOS 27 pour tests en ligne de commande). `swift test` : 1 test vert.
- 2026-12-22 : étape 6 faite, BetterLifeKit lié aux 4 cibles (vérifié dans `project.xcproj`). `xcodebuild` iOS sans signature : **BUILD SUCCEEDED**.
- 2026-12-22 : étape 7a OK, l'app tourne sur l'iPhone (Hello, world).
- À faire en début de Phase 1 : passer `SWIFT_VERSION` de 5.0 à 6.0 dans le projet (Xcode fermé). Isolation par défaut = MainActor (réglage Xcode 27).

### 2026-12-24 · Session 2
- `SWIFT_VERSION` 6.0 sur toutes les cibles, langue de développement `fr`, textes d'autorisation Santé, `BetterLife-Watch-Info.plist` (mode `workout-processing`).
- `BetterLifeKit` complet : score, sommeil, Santé, analyses, bilan, séances, progression, habitudes, rappels, badges, sauvegarde. 29 tests verts (`swift test`).
- App iPhone (5 onglets + accueil), widgets, complication, app montre (score, séances guidées, eau, habitudes, note), icône.
- Tests d'interface : 7 parcours iPhone dont une vraie lecture/écriture dans Santé, 2 parcours montre dont une séance complète. Plus 3 tests d'intégration.
- Constat iOS 27 : la demande Santé a 2 écrans, et le second présélectionne « 30 derniers jours ». L'accueil explique quoi choisir.

### 2026-12-24 · Session 2 (suite)
- Yann a testé l'app sur ses appareils. Demande : plus belle, et des manques à combler.
- Plan en 6 lots validé, style « Apple Forme ». Mode sombre imposé dans l'app iPhone.
- Lot 1, écran Aujourd'hui refait : anneaux par sous-score, 7 derniers jours, tuiles, verres d'eau (`UI/Theme.swift`, `Design/Components.swift`). 29 tests du package et le parcours Aujourd'hui passent.

- Yann veut pouvoir publier plus tard sans ressembler à Apple. Anneaux remplacés par une fleur à quatre pétales (`ScoreBloom`), nouvelles couleurs, nouvelle icône sans SF Symbol, mention santé. Règles et liste avant publication : `docs/APP-STORE.md`. Point ouvert : le nom BetterLife est déjà utilisé par d'autres apps.

### 2026-12-24 · Session 3 : lots 1 à 6
- Style étendu à toute l'app iPhone, à la montre et aux widgets.
- Nouveaux écrans : sommeil (phases, 14 nuits), état d'esprit (étiquettes, causes), saisie d'humeur, respiration guidée, programme de 8 semaines, détail de séance, séance guidée sur iPhone, historique tous sports, calendrier d'habitude, bilan illustré.
- Package : `Coach/`, `Figure/` (26 mouvements animés dessinés pour l'app), `Session/` (moteur de séance partagé iPhone et montre), `PersonalRecords`, `HabitStats`, `Mood`, `Trend`, `WaterStore`.
- Une variante plus dure remplace un exercice à partir de 15 reps (ou 60 s) réussies avec un ressenti de 3 ou moins.
- Siri et Raccourcis : ajouter un verre, mon score, commencer ma séance.
- Vérifié : une base créée avec l'ancienne version s'ouvre avec la nouvelle, sans perte.

### 2026-12-24 · Session 4 : phase 5
- Sauvegarde automatique hebdomadaire (8 fichiers gardés), question du soir sur iPhone et montre, score personnalisé, conclusions personnelles, quatre objectifs de 8 semaines avec avant / après, reprise d'une séance après fermeture de l'app, pas, poids et VO2 max.
- Politique de confidentialité (`CONFIDENTIALITE.md` et écran dans Réglages), manifeste de confidentialité Apple, contrôle d'accessibilité.
- Vérifié : une base créée avec la version précédente s'ouvre avec la nouvelle, sans perte.

## Problèmes connus / points ouverts

- **Non vérifié, demande les vrais appareils** : échange iPhone/montre, complication sur le cadran, vibrations et voix, fréquence cardiaque en séance, bilan par Apple Intelligence, mise à jour en arrière-plan. Pour la phase 4 : voir `VERIFICATIONS.md`.
- La mise à jour en arrière-plan demande Réglages > Général > Actualiser en arrière-plan activé pour BetterLife.
- Sauvegarde automatique dans iCloud Drive : elle contient encore les séances faites et les réponses du soir. À réévaluer face à la règle 5.1.3 avant une soumission (voir `APP-STORE.md`).
- La sauvegarde se fait à l'ouverture de l'app : sans ouverture, pas de sauvegarde.
