# BetterLife : cahier des charges pour Claude Code

> App iOS + watchOS de remise en forme physique et mentale, à usage personnel.
> Auteur : Yann Le Flohic. Version 1.0 du 21/12/2026.
> **Pour Claude Code :** ce fichier est la source de vérité du projet. Lis-le en entier avant d'écrire du code, et respecte la section 10 « Consignes de travail ».

---

## 1. Contexte et objectif

- Je reprends le sport de zéro en janvier 2027 (2 à 3 séances par semaine : poids du corps à la maison, badminton, vélo et salle de temps en temps).
- Je veux suivre ma forme **physique ET mentale** (sommeil, humeur, stress, habitudes) et **analyser** ces données.
- Je n'ai **jamais écrit de Swift**. Tu codes l'app, et j'apprends ensuite en lisant le code et les fiches `LEARNING.md` (voir section 10).
- Usage **personnel uniquement**, pas de publication sur l'App Store pour l'instant.

## 2. Matériel et contraintes

| Élément | Valeur |
|---|---|
| Montre | Apple Watch Series 12 GPS, watchOS 27 |
| Téléphone | iPhone 17, iOS 27 (Apple Intelligence disponible) |
| Mac | MacBook Air M3, 8 Go de RAM : éviter les simulateurs lourds, tester de préférence sur les appareils réels |
| Compte développeur | **Gratuit (Personal Team)** |
| Budget | 0 € : aucune dépendance ni service payant |

**Conséquences du compte gratuit (à respecter) :**
- Pas d'iCloud / CloudKit et pas de notifications push distantes. Toutes les données restent **en local** (SwiftData + HealthKit).
- Les capabilities **HealthKit** et **App Groups** sont nécessaires. Signale-moi tout de suite si la signature échoue au premier build.
- L'app doit être réinstallée depuis Xcode tous les 7 jours. Les données doivent **survivre à une réinstallation** : SwiftData dans le conteneur App Group, avec un bouton d'export / import JSON en secours.
- Le Temps d'écran n'est **pas lisible** (Family Controls réservé aux comptes payants). Le côté « écrans » se limite à un rappel.

## 3. Stack technique imposée

- **Swift 6, SwiftUI**, architecture **MVVM** simple avec `@Observable`.
- **SwiftData** pour les données propres à l'app.
- **HealthKit** comme source de vérité pour les données de santé (on lit le natif, on écrit nos entraînements et l'eau).
- **Swift Charts** pour les graphiques.
- **WidgetKit** pour la complication watchOS et le widget iPhone.
- **WatchConnectivity** pour synchroniser programmes et séances entre l'iPhone et la montre.
- **FoundationModels** (IA locale d'Apple) pour le bilan hebdo, avec repli sur des règles.
- **AVSpeechSynthesizer** (voix, en français) et les haptiques watchOS pour le guidage des séances.
- **UserNotifications** pour les rappels locaux.
- **SF Symbols** pour toutes les illustrations d'exercices.
- **Aucune librairie tierce.**
- Les API iOS/watchOS 27 sont récentes : **vérifie la documentation à jour** (Context7 ou la doc Apple) avant d'utiliser une API dont tu n'es pas sûr.

## 4. Architecture du projet

```
BetterLife/
├── BetterLife (iOS)              → app iPhone : dashboard, analyses, éditeur, réglages
├── BetterLife Watch App          → app montre : séances guidées, score, saisie rapide
├── BetterLifeWidgets (iOS)       → widget iPhone (score du jour)
├── BetterLifeWatchWidgets        → complication cadran (score du jour)
└── Packages/BetterLifeKit        → package Swift partagé
    ├── Models/        (modèles SwiftData)
    ├── Health/        (HealthKitService : lectures / écritures)
    ├── Scoring/       (calcul du score de forme, logique pure et testable)
    ├── Analytics/     (agrégations, corrélations, bilan)
    └── Shared/        (constantes, App Group ID, utilitaires)
```

- Le **calcul du score** est fait par une fonction pure dans `BetterLifeKit/Scoring`, couverte par des **tests unitaires**.
- Les widgets lisent un **snapshot** (JSON) écrit dans le conteneur App Group par l'app. Ils ne font pas eux-mêmes de requête HealthKit lourde.
- Après chaque mise à jour du score : `WidgetCenter.shared.reloadAllTimelines()`.

## 5. Données

### 5.1 HealthKit : lecture
- Sommeil : `sleepAnalysis` (phases + heures de coucher et de lever)
- VFC : `heartRateVariabilitySDNN`
- FC au repos : `restingHeartRate`
- État d'esprit : `HKStateOfMind` (valence entre -1 et 1, étiquettes, associations)
- Entraînements : `HKWorkout` (y compris ceux faits avec l'app Exercice native)
- Énergie active, minutes d'exercice
- Eau : `dietaryWater`
- Minutes de pleine conscience : `mindfulSession`

### 5.2 HealthKit : écriture
- Entraînements lancés dans BetterLife (`HKWorkoutSession` + `HKLiveWorkoutBuilder` sur la montre)
- Eau : `dietaryWater`

### 5.3 SwiftData : modèles de l'app (proposition, à affiner)
- `Exercise` : nom, symbole SF, type (reps / durée), consignes, niveau de difficulté
- `WorkoutTemplate` : nom, liste ordonnée de `WorkoutStep` (exercice, reps ou durée, repos), tours
- `WorkoutLog` : date, template, résultats par étape (reps réalisées, ressenti de 1 à 5), lien vers l'UUID du `HKWorkout`
- `ProgressionState` : niveau actuel par exercice, historique des ajustements
- `JournalEntry` : date, texte (saisi ou dicté)
- `Habit` : nom, symbole, type (booléen / quantité), objectif, unité, actif
- `HabitLog` : habitude, date, valeur
- `DailyScore` : date, score global, sous-scores, données manquantes
- `Badge` : identifiant, date d'obtention
- `Settings` : objectifs, horaires des rappels, pondérations du score

## 6. Fonctionnalités

Priorités : **V1** = à livrer en premier (janvier), **V2** = ensuite, **V3** = bonus.

### M1. Score de forme du jour (V1)
Score de **0 à 100**, calculé chaque matin et recalculé quand de nouvelles données arrivent.

| Sous-score | Poids par défaut | Calcul |
|---|---|---|
| Sommeil | 30 % | Durée vs objectif (8 h par défaut), plus la régularité (écart de l'heure de coucher par rapport à la moyenne des 7 derniers jours) |
| Récupération | 35 % | VFC de la nuit comparée à la ligne de base sur 30 jours (z-score), plus l'écart de la FC au repos par rapport à sa base |
| État d'esprit | 15 % | Moyenne de la valence `HKStateOfMind` des dernières 24 h, ramenée sur 0 à 100 |
| Charge d'entraînement | 20 % | Ratio charge aiguë (7 j) / charge chronique (28 j). Zone idéale entre 0,8 et 1,3. Trop bas ou trop haut fait baisser le score |

- **Données manquantes** : on recalcule en répartissant les poids sur les sous-scores disponibles, et on l'affiche (« sans données d'humeur »).
- **Calibration** : tant qu'il y a moins de 7 jours d'historique, afficher « Calibration en cours (X/7 jours) ».
- Pondérations modifiables dans les réglages.
- Une phrase d'explication sous le score (ex. « Sommeil court, mais bonne récupération »).
- **Critères d'acceptation** : tests unitaires sur les cas nominaux, les données manquantes, la calibration et les valeurs extrêmes.

### M2. Complication et widget (V1)
- **Complication watchOS** (accessoryCircular + accessoryRectangular) : le score et une jauge, la rectangulaire ajoute le sous-score le plus faible.
- **Widget iPhone** (petit + moyen) : le score, les 4 sous-scores, une tendance sur 7 jours.
- Un tap ouvre l'app sur le détail du score.

### M3. Analyses (V1)
- Graphiques **semaine / mois** (Swift Charts) : score, sommeil, VFC, FC au repos, état d'esprit, entraînements, eau, habitudes.
- **Corrélations** : coefficient de Pearson entre deux métriques au choix (ex. sommeil et humeur, sport et VFC), calculé seulement à partir de **14 jours de données**. Affichage en nuage de points et phrase simple (« corrélation modérée positive »), avec un rappel que corrélation ≠ causalité.
- **Export** CSV et JSON de toutes les données (feuille de partage iOS), et **import** JSON (sauvegarde / restauration).

### M4. Bilan hebdo (V1)
- Généré chaque lundi matin pour la semaine écoulée, et consultable dans un historique.
- Si `SystemLanguageModel` est disponible : **résumé par l'IA locale** à partir d'un récapitulatif chiffré (moyennes, tendances, meilleurs et pires jours, séances faites, habitudes tenues). Ton bienveillant, 5 à 8 phrases, en français, **aucun conseil médical**.
- Sinon : **bilan par règles** (variations en %, points forts, points faibles).
- Notification locale « Ton bilan de la semaine est prêt ».

### M5. Séances guidées sur la montre (V2)
- Lancer une séance depuis la montre. Démarre un `HKWorkoutSession` (FC, calories) enregistré dans Santé.
- Écran par étape : **symbole SF de l'exercice**, nom, reps ou minuteur, étape suivante.
- **Vibrations** aux transitions (début, repos, 3-2-1, fin) et **annonces vocales** en français (« Pompes, 10 répétitions »), avec la possibilité de couper la voix.
- Pause, passer l'étape, terminer. En fin de séance : saisie des reps réellement faites et du ressenti (1 à 5).
- Les entraînements natifs (badminton, vélo, salle via l'app Exercice) sont **lus** depuis HealthKit et comptent dans la charge et les analyses.

### M6. Éditeur de séances et progression automatique (V2)
- Sur l'iPhone : créer, modifier, réordonner des séances à partir d'une bibliothèque d'exercices au poids du corps (pompes, squats, fentes, gainage, burpees, mountain climbers, etc.), chacun associé à un SF Symbol.
- Envoi des séances à la montre via WatchConnectivity.
- **Progression automatique** : après chaque séance, si toutes les reps sont faites avec un ressenti ≤ 3, on augmente l'exercice (+1 ou 2 reps, ou +5 à 10 s). Si l'objectif est raté ou le ressenti = 5, on maintient ou on baisse. Jamais plus d'une augmentation par semaine et par exercice (reprise de zéro).
- Historique des ajustements visible.

### M7. Journal (V2)
- Notes texte sur l'iPhone, avec dictée sur la montre (champ texte natif watchOS).
- L'**état d'esprit** reste saisi dans l'app native Pleine conscience. BetterLife le lit et l'affiche à côté du journal.

### M8. Habitudes (V2)
- **Eau** : bouton rapide +25 cl sur la montre et l'iPhone, écrit dans HealthKit, avec un objectif quotidien.
- **Lecture** : minutes ou oui / non par jour.
- **Habitudes perso** configurables (booléennes ou quantitatives, avec objectif).

### M9. Notifications locales (V2)
- **Eau** : rappels dans la journée (plage horaire et intervalle réglables), désactivés si l'objectif est atteint.
- **Coucher / écrans** : à une heure réglable (« Pose les écrans, coucher dans 30 min »).
- **Humeur le soir** : invite à noter l'état d'esprit dans Pleine conscience.

### M10. Badges et niveaux (V3)
- Badges : première séance, 10 / 50 / 100 séances, 4 semaines d'affilée à 2 séances ou plus, objectif d'eau tenu 7 jours, etc.
- Niveaux : XP gagnée par les séances et les habitudes tenues.
- Rester sobre (style natif), sans notifications intrusives.

## 7. Interface (natif Apple, sobre)

- Composants SwiftUI standard, couleurs système, mode sombre automatique, Dynamic Type.
- **Accessibilité** : labels VoiceOver sur tous les éléments, contrastes conformes.
- **iPhone** (TabView) : Aujourd'hui (score + détail) · Analyses · Séances · Habitudes & journal · Réglages.
- **Montre** : Score du jour · Démarrer une séance · Eau +25 cl · Habitudes du jour.
- **Onboarding** : demande des autorisations HealthKit et notifications, objectifs de base (sommeil, eau, séances par semaine).

## 8. Hors périmètre

- Synchronisation iCloud, comptes utilisateurs, backend.
- Lecture du Temps d'écran.
- Publication sur l'App Store.
- Conseils médicaux ou diagnostics.

## 9. Plan de développement

**Phase 0 : mise en place** (guide-moi pas à pas, je n'ai jamais utilisé Xcode)
1. Création du projet Xcode « iOS App with Watch App » (c'est moi qui le fais dans Xcode, en suivant tes instructions précises).
2. Ajout des capabilities HealthKit et App Groups sur toutes les cibles, création du package `BetterLifeKit`.
3. Activation du mode développeur sur l'iPhone et la montre, premier build sur les appareils réels.

**Phase 1 (V1)** : M1 Score, M2 Complication + widget, M3 Analyses + export, M4 Bilan hebdo.
**Phase 2 (V2)** : M5 Séances guidées, M6 Éditeur + progression, M7 Journal, M8 Habitudes, M9 Notifications.
**Phase 3 (V3)** : M10 Badges.

Chaque phase se termine par : build OK sur les deux appareils, tests unitaires verts, une courte liste de vérifications manuelles à faire, et un commit Git.

## 10. Consignes de travail pour Claude Code

1. **Tu codes tout**, mais je dois pouvoir apprendre ensuite :
   - commentaires **en français** sur les parties non évidentes (pas sur chaque ligne) ;
   - à la fin de chaque module, crée `docs/LEARNING-<module>.md` : concepts Swift/SwiftUI utilisés, rôle de chaque fichier, schéma du flux de données, 3 exercices pour reproduire seul.
2. **Avant chaque phase**, présente ton plan (fichiers créés ou modifiés) et attends mon accord.
3. Pour les actions à faire dans l'interface d'Xcode (cibles, capabilities, signature), donne-moi des **instructions clic par clic**, car tu ne peux pas les faire toi-même.
4. Un module à la fois, et des **commits Git** clairs (en français).
5. Si une fonctionnalité n'est pas faisable avec un compte gratuit ou dans watchOS / iOS 27, **dis-le** et propose une alternative au lieu de la contourner.
6. Pas de données inventées : en l'absence de données HealthKit, affiche un état vide explicite. Prévois un **jeu de données de démo** activable dans les réglages (pour les aperçus SwiftUI et les tests).

---

### Premier prompt à donner à Claude Code
```
Lis BetterLife-SPEC.md en entier. Je n'ai jamais utilisé Swift ni Xcode.
Commence par la Phase 0 : guide-moi pas à pas pour créer le projet,
puis propose-moi ton plan pour la Phase 1 avant de coder.
```
