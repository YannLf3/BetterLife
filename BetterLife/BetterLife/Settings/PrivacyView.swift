import SwiftUI

/// Même contenu que docs/CONFIDENTIALITE.md : modifier les deux ensemble.
struct PrivacyView: View {
    static let url = URL(string: "https://github.com/YannLf3/BetterLife/blob/main/docs/CONFIDENTIALITE.md")!

    private static let sections: [(String, String)] = [
        ("En bref", "BetterLife n'a ni serveur, ni compte, ni publicité, ni outil de mesure d'audience. Le développeur ne reçoit aucune de tes données."),
        ("Ce que l'app lit dans Santé", "Sommeil, variabilité et fréquence cardiaques, énergie active, minutes d'exercice, entraînements et effort, état d'esprit, pleine conscience, eau, pas, poids et VO2 max. Uniquement avec ton accord, pour calculer ton score, tes analyses et tes conseils sur ton iPhone et ta montre."),
        ("Ce que l'app écrit dans Santé", "L'eau, les séances avec leur énergie et leur fréquence cardiaque, l'humeur et les minutes de respiration que tu enregistres."),
        ("Ce que l'app garde", "Tes scores, bilans, séances, habitudes, notes, réponses du soir et réglages, dans l'espace privé de l'app. Les bilans sont rédigés sur l'iPhone."),
        ("Ce qui peut sortir de l'app", "Seulement ce que tu demandes : un export que tu partages, ou la sauvegarde automatique dans le dossier que tu choisis. Cette sauvegarde ne contient pas les mesures lues dans Santé. Si ton dossier est dans un service en ligne, les règles de ce service s'appliquent."),
        ("Garder, retirer, supprimer", "Les données restent tant que l'app est installée. Tu retires l'accès dans Réglages > Apps > Santé > Accès aux données > BetterLife. Supprimer l'app de l'iPhone et de la montre efface ce qu'elle garde. Ce qui a été écrit dans Santé, tes exports et tes sauvegardes se suppriment là où ils sont.")
    ]

    var body: some View {
        ThemedList {
            ForEach(Self.sections, id: \.0) { title, text in Section(title) { Text(text) } }
            Section { Link("Voir la version en ligne", destination: Self.url) }
        }
        .navigationTitle("Confidentialité")
        .navigationBarTitleDisplayMode(.inline)
    }
}
