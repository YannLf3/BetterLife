# Plan Phase 1 (V1) : M1 Score · M2 Widgets · M3 Analyses · M4 Bilan hebdo

> Statut : **proposé, en attente de validation**. Rien n'est codé avant ton accord.

## Ordre de livraison

| # | Étape | Contenu | Test / vérif |
|---|---|---|---|
| 1 | Socle `BetterLifeKit` | Modèles SwiftData (`DailyScore`, `WeeklyReport`, `AppSettings`), `AppGroup` (ID, conteneur partagé), `ScoreSnapshot` (JSON pour widgets) | build |
| 2 | **M1 Scoring** (logique pure) | `ScoreEngine` : 4 sous-scores, poids, redistribution si données manquantes, calibration, phrase d'explication | tests unitaires (nominal, manquant, calibration, extrêmes) |
| 3 | HealthKit | `HealthKitService` : lecture sommeil, VFC, FC repos, State of Mind, entraînements, énergie, eau, pleine conscience ; autorisations | sur iPhone réel |
| 4 | Données de démo | `DemoDataProvider` activable dans Réglages (aperçus + tests) | aperçus SwiftUI |
| 5 | App iPhone : Aujourd'hui | TabView (Aujourd'hui · Analyses · Réglages ; les onglets V2 viendront en Phase 2), onboarding (autorisations + objectifs), écran score + détail, Réglages (poids, objectifs, démo) | manuel |
| 6 | **M2 Widgets** | Widget iPhone petit/moyen + complication montre circulaire/rectangulaire, lecture du snapshot, tap → détail du score | manuel |
| 7 | Sync montre | `WatchSync` (WatchConnectivity) : l'iPhone envoie le snapshot à la montre → la montre l'écrit dans son App Group → recharge la complication. Écran montre « Score du jour » | manuel |
| 8 | **M3 Analyses** | Graphiques semaine/mois (Swift Charts), corrélation de Pearson (≥ 14 jours) + nuage de points, export CSV/JSON, import JSON | tests unitaires Pearson + manuel |
| 9 | **M4 Bilan hebdo** | Récap chiffré → FoundationModels si dispo, sinon règles ; historique ; notification lundi matin | tests unitaires bilan par règles |
| 10 | Clôture | build iPhone + montre, tests verts, checklist manuelle, commit Git | — |

Un commit Git par étape.

## Fichiers prévus

```
Packages/BetterLifeKit/
  Package.swift
  Sources/BetterLifeKit/
    Shared/   AppGroup.swift, ScoreSnapshot.swift, SnapshotStore.swift, DateHelpers.swift
    Models/   DailyScore.swift, WeeklyReport.swift, AppSettings.swift, ModelContainerFactory.swift
    Health/   HealthKitService.swift, HealthMetrics.swift, DemoDataProvider.swift
    Scoring/  ScoreEngine.swift, ScoreInputs.swift, ScoreResult.swift
    Analytics/ Correlation.swift, MetricSeries.swift, WeeklySummaryBuilder.swift,
               RuleBasedReport.swift, AIReportGenerator.swift, DataExporter.swift
  Tests/BetterLifeKitTests/
    ScoreEngineTests.swift, CorrelationTests.swift, RuleBasedReportTests.swift

BetterLife/ (app iPhone)
  BetterLifeApp.swift, RootView.swift, Onboarding/OnboardingView.swift
  Today/TodayView.swift, TodayViewModel.swift, ScoreDetailView.swift
  Analytics/AnalyticsView.swift, AnalyticsViewModel.swift, CorrelationView.swift
  Reports/ReportsView.swift
  Settings/SettingsView.swift
  Services/WatchSync.swift, NotificationScheduler.swift, ScoreRefresher.swift

BetterLife Watch App/
  BetterLifeApp.swift, ScoreView.swift, WatchSync.swift
BetterLifeWidgets/          ScoreWidget.swift (petit + moyen)
BetterLifeWatchWidgets/     ScoreComplication.swift (circulaire + rectangulaire)
```

## Choix techniques à valider

1. **Pas de fiches `LEARNING-*.md`** (tu ne veux pas apprendre Swift via ce projet). Commentaires en français seulement là où c'est non évident.
2. **Tests unitaires gardés** uniquement sur la logique pure (score, corrélation, bilan par règles) : peu coûteux, et ça évite un score faux.
3. **Historique pris dans Santé** : les lignes de base (VFC 30 j, FC repos, sommeil 7 j, charge 28 j) sont calculées depuis l'historique HealthKit existant. Si ta montre a déjà des mois de données, **pas d'attente de calibration**. La calibration ne s'affiche que si Santé a < 7 jours de données.
4. **Charge d'entraînement** = durée (min) × effort de la séance (note d'effort Apple si présente, sinon 5/10). Si aucune séance sur 28 jours (reprise de zéro) : sous-score marqué « manquant », poids redistribué, phrase « pas encore d'entraînement ».
5. **Complication montre** : le conteneur App Group n'est **pas partagé** entre iPhone et montre. Donc la montre reçoit le score de l'iPhone via WatchConnectivity (avancé de V2 à V1, sinon la complication reste vide).
6. **« Calculé chaque matin »** : iOS ne garantit pas une exécution à heure fixe. Le score est recalculé à l'ouverture de l'app et quand Santé signale de nouvelles données (HealthKit Background Delivery). En pratique, la nuit de sommeil arrive le matin quand tu prends l'iPhone.
7. **Bilan hebdo** : notification locale programmée le lundi à 8 h ; le bilan est généré à l'ouverture de l'app (iOS ne permet pas de faire tourner l'IA en arrière-plan de façon fiable).
8. **Données de démo** : jeu de 60 jours généré de façon déterministe, clairement étiqueté « DÉMO » à l'écran.

## Risques

| Risque | Probabilité | Parade |
|---|---|---|
| App Groups ou HealthKit refusés avec compte gratuit | faible à moyenne | Signalé au 1er build ; repli : stockage local par app + snapshot envoyé à la montre |
| API iOS/watchOS 27 changées vs ma mémoire | moyenne | Vérification doc à jour (Context7/Apple) avant chaque API récente (FoundationModels, State of Mind, WidgetKit) |
| `SystemLanguageModel` indisponible (Apple Intelligence désactivée, langue) | moyenne | Bilan par règles automatique |
| Mac 8 Go | moyenne | Tests de logique en ligne de commande (rapides), pas de simulateur, test sur appareils |

## Complexité : moyenne-haute (Phase 1 ≈ 10 étapes, chacune livrable et testable seule)
