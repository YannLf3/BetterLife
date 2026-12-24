# BetterLife : suivi d'avancement

> **Pour reprendre dans une nouvelle session Claude Code :** « Lis docs/AVANCEMENT.md puis docs/BetterLife-SPEC.md et reprends là où on s'est arrêtés. »
> Ce fichier est mis à jour à la fin de chaque tâche.

## Où on en est

- **Phase actuelle :** Phase 0, étapes 1 à 6 ✅, 7a (iPhone) ✅. Étape 7b (montre) à faire par Yann.
- **Prochaine action :** `docs/PHASE0-GUIDE.md` étape 7, puis revenir dans Claude Code.
- **GitHub :** https://github.com/YannLf3/BetterLife (public, MIT). Pousser après chaque commit si Yann le demande.
- **En attente de validation :** plan Phase 1 (`docs/PHASE1-PLAN.md`).

## Tableau de bord

| Phase | Module | Statut |
|---|---|---|
| 0 | Mise en place Xcode, cibles, capabilities, package, 1er build | 🟡 en cours |
| 1 | M1 Score | ⚪ plan proposé |
| 1 | M2 Complication + widget | ⚪ plan proposé |
| 1 | M3 Analyses + export | ⚪ plan proposé |
| 1 | M4 Bilan hebdo | ⚪ plan proposé |
| 2 | M5 à M9 | ⚪ |
| 3 | M10 Badges | ⚪ |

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

## Problèmes connus / points ouverts

- À vérifier au 1er build : App Groups et HealthKit acceptés par le compte gratuit (Personal Team).
