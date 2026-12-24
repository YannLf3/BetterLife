import BetterLifeKit
import SwiftData
import SwiftUI

struct BadgesView: View {
    @Environment(AppModel.self) private var model
    @Query private var badges: [Badge]

    var body: some View {
        let xp = BadgeEngine.xp(model.badgeStats)
        let level = BadgeEngine.level(xp: xp)
        let dates = Dictionary(badges.map { ($0.id, $0.date) }, uniquingKeysWith: { $1 })
        let earned = model.settings.demoMode ? BadgeEngine.earned(model.badgeStats) : Set(dates.keys)
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Niveau \(level.level)").font(.title2.bold())
                    ProgressView(value: level.progress)
                    Text("\(xp) XP, prochain niveau à \(level.next) XP").font(.subheadline).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
                DemoBadge()
            } footer: {
                Text("Séance : 50 XP. Objectif d'eau : 10 XP. Habitude tenue : 10 XP.")
            }
            Section("Badges") {
                ForEach(BadgeEngine.all) { badge in
                    let isEarned = earned.contains(badge.id)
                    HStack(spacing: 14) {
                        Image(systemName: badge.symbol).font(.title2).frame(width: 36)
                            .foregroundStyle(isEarned ? AnyShapeStyle(.yellow) : AnyShapeStyle(.tertiary))
                        VStack(alignment: .leading) {
                            Text(badge.title).foregroundStyle(isEarned ? .primary : .secondary)
                            Text(detail(badge, earned: isEarned, date: dates[badge.id])).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(isEarned ? "Obtenu" : "Pas encore obtenu")
                }
            }
        }
        .navigationTitle("Badges et niveau")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detail(_ badge: BadgeDefinition, earned: Bool, date: Date?) -> String {
        guard earned, let date, !model.settings.demoMode else { return badge.detail }
        return "Obtenu le \(date.formatted(.dateTime.day().month(.wide).year().locale(.french)))"
    }
}
