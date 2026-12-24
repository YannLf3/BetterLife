# Publier sur l'App Store un jour : ce qu'il faut respecter

Relevé le 2026-12-24. Relire les règles d'Apple avant une vraie soumission. Ce n'est pas un avis juridique.

## Déjà réglé
- **Pas d'anneaux d'activité.** Apple réserve ce motif aux données Bouger / M'entraîner / Me lever. BetterLife utilise sa propre fleur à quatre pétales (`ScoreBloom`), avec ses propres couleurs.
- **Icône dessinée pour l'app.** Aucun SF Symbol : ils sont interdits dans les icônes et les logos.
- **Mention santé** dans le détail du score : pas un dispositif médical, parler à un médecin.

## Règles à garder en tête en codant
- SF Symbols : seulement dans l'interface, jamais dans l'icône, un logo ou les visuels de marque. Ne pas modifier ceux qui représentent un produit Apple.
- Aucune copie d'un écran d'une app Apple ou d'une autre app.
- Expliquer comment le score est calculé, ne promettre aucun résultat médical.
- Ne jamais écrire de fausses données dans Santé (le mode démo n'écrit rien).
- Personnages, sons et textes : créés pour l'app.

## À faire avant une soumission
- [ ] **Nom** : plusieurs apps santé s'appellent déjà BetterLife. Choisir un nom distinctif et vérifier les marques (INPI, EUIPO).
- [ ] Compte Apple Developer payant.
- [ ] Vérifier que les séances sur iPhone s'enregistrent sans mode arrière-plan.
- [x] Politique de confidentialité : `docs/CONFIDENTIALITE.md`, lisible en ligne sur GitHub, reprise dans Réglages > Confidentialité.
- [ ] Mettre son adresse sur la fiche App Store, et un vrai moyen de contact.
- [x] Manifeste de confidentialité (`PrivacyInfo.xcprivacy`) dans l'app iPhone et l'app montre.
- [ ] **Sauvegarde automatique et règle 5.1.3** : « may not store personal health information in iCloud ». Les mesures de Santé sont exclues, mais les séances et les réponses du soir restent. Avant de soumettre : les retirer aussi, ou limiter la sauvegarde au dossier local.
- [ ] Déclarer les données de santé utilisées sur la fiche App Store.

## Pistes de nom
Aucune app du même nom dans la recherche App Store France le 2026-12-24 (cinq premiers résultats seulement) : **Éclosio**, **Élanflore**, **Formélia**, **Tonyflore**. Écartés : Pétalia (deux apps), Refleurir (proche d'Afterbloom). Ce n'est pas une recherche de marque : vérifier sur data.inpi.fr et EUIPO avant de choisir.

## Sources
- https://developer.apple.com/app-store/review/guidelines/ (1.4.1, 4.1, 5.1.1, 5.1.3, 5.2.5)
- https://developer.apple.com/design/human-interface-guidelines/activity-rings
- https://developer.apple.com/design/human-interface-guidelines/sf-symbols
