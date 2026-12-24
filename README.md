# BetterLife

App iOS + watchOS personnelle de remise en forme physique et mentale : score de forme du jour (sommeil, récupération, état d'esprit, charge d'entraînement), analyses, bilan hebdo, séances guidées sur l'Apple Watch.

- Swift 6, SwiftUI, SwiftData, HealthKit, Swift Charts, WidgetKit. Aucune dépendance tierce.
- Toutes les données restent **sur l'appareil** (pas de serveur, pas de compte). Sauvegarde automatique facultative dans un dossier choisi, sans les mesures de Santé. [Confidentialité](docs/CONFIDENTIALITE.md).
- Projet personnel, non publié sur l'App Store. Pas de conseil médical.

## Documentation
- [Cahier des charges](docs/BetterLife-SPEC.md)
- [Suivi d'avancement](docs/AVANCEMENT.md)

## Compiler soi-même
Ouvrir `BetterLife/BetterLife.xcodeproj` dans Xcode 27+, remplacer l'équipe de signature (Team), le préfixe des bundle IDs (`com.yannleflohic`) et l'App Group (`group.com.yannleflohic.BetterLife`) par les vôtres.

## Licence
[MIT](LICENSE)
