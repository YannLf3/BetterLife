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
        TilePage(glow: Theme.habits) {
            DemoBadge()
            Card {
                HStack(spacing: 16) {
                    BrandFlower().frame(width: 72).saturation(0.35 + 0.65 * level.progress)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Niveau \(level.level)").font(.system(.title, design: .rounded, weight: .bold))
                        ProgressView(value: level.progress).tint(Theme.habits)
                        Text("\(xp) XP, prochain niveau à \(level.next) XP").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            Text("Séance : 50 XP. Objectif d'eau : 10 XP. Habitude tenue : 10 XP.").font(.footnote).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 14) {
                ForEach(BadgeEngine.all) { badge in
                    let isEarned = earned.contains(badge.id)
                    VStack(spacing: 8) {
                        ZStack {
                            BrandFlower().rotationEffect(.degrees(45)).saturation(isEarned ? 1 : 0).opacity(isEarned ? 1 : 0.18)
                            Image(systemName: badge.symbol).font(.title2.weight(.bold)).foregroundStyle(isEarned ? .black : .secondary)
                                .frame(width: 44, height: 44).background(isEarned ? AnyShapeStyle(.white) : AnyShapeStyle(Theme.tile), in: .circle)
                        }
                        .frame(width: 74, height: 74).padding(8)
                        Text(badge.title).font(.system(.headline, design: .rounded)).foregroundStyle(isEarned ? .primary : .secondary)
                        Text(detail(badge, earned: isEarned, date: dates[badge.id])).font(.caption).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .padding(12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .background(Theme.tile, in: .rect(cornerRadius: 22))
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
