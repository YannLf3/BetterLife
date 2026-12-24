import BetterLifeKit
import SwiftData
import SwiftUI

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @Query(sort: \WeeklyReport.weekStart, order: .reverse) private var reports: [WeeklyReport]
    @State private var progress = 0.0

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    DemoBadge()
                    if let score = model.today {
                        WeekStrip(scores: Array(model.scores.suffix(7)))
                        hero(score)
                        if score.status == .noData { noDataHelp }
                        if let advice = model.advice { CoachCard(advice: advice) }
                        if score.status != .noData { tiles(score) }
                    } else if model.hasLoaded {
                        noDataHelp
                    } else {
                        ProgressView("Lecture de Santé…").padding(60)
                    }
                    CheckInCard()
                    if programIsDone { programDoneCard }
                    MoodCard()
                    Card { WaterRow() }
                    reportCard
                }
                .padding(.horizontal)
                .padding(.bottom)
            }
            .background { ScreenGlow(color: model.today?.total == nil ? Theme.sleep : DayScore.color(for: model.today?.total)) }
            .navigationTitle("Aujourd'hui")
            .refreshable { await model.refresh() }
            .navigationDestination(isPresented: $model.showScoreDetail) { ScoreDetailView() }
            .toolbar {
                NavigationLink { BadgesView() } label: { Label("Badges et niveau", systemImage: "trophy") }
            }
        }
    }

    private func hero(_ score: DayScore) -> some View {
        Button { model.showScoreDetail = true } label: {
            VStack(spacing: 14) {
                ScoreBloom(score: score, progress: progress)
                    .frame(width: 270, height: 270)
                VStack(spacing: 4) {
                    if let total = score.total {
                        Text(headline(total)).font(.system(.title2, design: .rounded, weight: .bold)).foregroundStyle(DayScore.color(for: total))
                    }
                    Text(score.explanation).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .contentShape(.rect)
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("scoreDetail")
        .accessibilityHint("Ouvre le détail du score")
        .onAppear {
            guard progress == 0 else { return }
            withAnimation(reduceMotion ? nil : .spring(duration: 1.1, bounce: 0.12).delay(0.1)) { progress = 1 }
        }
    }

    private var programIsDone: Bool {
        model.settings.currentProgram.map { Calendar.betterLife.daysBetween($0.start, .now) >= 7 * TrainingProgram.weeks($0.goal).count } ?? false
    }

    private var programDoneCard: some View {
        NavigationLink { ProgramView() } label: {
            Card {
                HStack {
                    TileTitle("8 semaines terminées", symbol: "flag.checkered", color: Theme.load)
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
                }
                Text("Regarde ton avant / après et choisis la suite.").font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(PressableStyle())
    }

    private func headline(_ total: Double) -> String {
        switch total {
        case 85...: "Excellente forme"
        case 70..<85: "Bonne forme"
        case 45..<70: "Forme moyenne"
        default: "Journée à ménager"
        }
    }

    private func tiles(_ score: DayScore) -> some View {
        // Une seule colonne avec les très grands textes.
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: typeSize.isAccessibilitySize ? 1 : 2)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(SubscoreKind.allCases) { kind in
                NavigationLink {
                    switch kind {
                    case .sleep: SleepView()
                    case .mind: MoodView()
                    case .recovery, .load: ScoreDetailView()
                    }
                } label: {
                    SubscoreTile(kind: kind, value: score.subscores[kind], fact: fact(kind),
                                 history: model.scores.suffix(7).map { $0.subscores[kind] })
                }
                .buttonStyle(PressableStyle())
            }
        }
    }

    /// La mesure concrète derrière le sous-score.
    private func fact(_ kind: SubscoreKind) -> String {
        let day = model.todayMetrics
        switch kind {
        case .sleep: return day?.sleepHours?.hoursText ?? "Pas de nuit mesurée"
        case .recovery: return day?.hrv.map { "VFC \($0.french()) ms" } ?? day?.restingHR.map { "Repos \($0.french()) bpm" } ?? "Pas de mesure"
        case .mind: return MoodText.label(day?.mood) ?? "Pas noté"
        case .load:
            let count = model.metrics.suffix(7).reduce(0) { $0 + $1.workoutCount }
            return "\(count) séance\(count > 1 ? "s" : "") en 7 j"
        }
    }

    private var noDataHelp: some View {
        ContentUnavailableView("Pas encore de données", systemImage: "heart.text.square", description: Text(
            "Porte ta montre, y compris la nuit. Si Santé contient déjà des données, vérifie l'accès : Réglages > Apps > Santé > Accès aux données > BetterLife."))
    }

    @ViewBuilder private var reportCard: some View {
        let text = model.settings.demoMode ? model.demoReport : reports.first?.text
        if let text {
            NavigationLink { ReportsView() } label: {
                Card {
                    HStack {
                        TileTitle("Bilan de la semaine", symbol: "sparkles", color: Theme.habits)
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    Text(text).font(.subheadline).foregroundStyle(.secondary).lineLimit(3).multilineTextAlignment(.leading)
                }
            }
            .buttonStyle(PressableStyle())
        }
    }
}

/// Les 7 derniers jours, une petite fleur par jour.
private struct WeekStrip: View {
    let scores: [DayScore]

    var body: some View {
        HStack {
            ForEach(scores) { score in
                let isToday = Calendar.betterLife.isDateInToday(score.day)
                VStack(spacing: 6) {
                    Text(score.day.formatted(.dateTime.weekday(.narrow).locale(.french)))
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(isToday ? .primary : .secondary)
                    ScoreBloom(score: score, showsTotal: false).frame(width: 32, height: 32)
                    Text(score.total.map { "\(Int($0.rounded()))" } ?? "–")
                        .font(.system(.caption2, design: .rounded, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(isToday ? .primary : .secondary)
                }
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(isToday ? Color.white.opacity(0.12) : .clear, in: .rect(cornerRadius: 16, style: .continuous))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(score.day.formatted(.dateTime.weekday(.wide).locale(.french)))
                .accessibilityValue(score.total.map { "\(Int($0.rounded())) sur 100" } ?? "Pas de score")
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}

private struct SubscoreTile: View {
    let kind: SubscoreKind
    let value: Double?
    let fact: String
    let history: [Double?]

    var body: some View {
        Card {
            TileTitle(kind.title, symbol: kind.symbol, color: kind.color)
            HStack(alignment: .bottom) {
                Text(value.map { "\(Int($0.rounded()))" } ?? "–")
                    .font(.system(size: 38, weight: .bold, design: .rounded)).monospacedDigit()
                Spacer()
                bars
            }
            Text(fact).font(.footnote).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue("\(value.map { "\(Int($0.rounded())) sur 100" } ?? "Pas de données"), \(fact)")
    }

    /// 7 jours : aujourd'hui en couleur pleine, un jour sans donnée en gris.
    private var bars: some View {
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(history.indices, id: \.self) { index in
                let value = history[index]
                Capsule()
                    .fill(value == nil ? Color.white.opacity(0.15) : kind.color.opacity(index == history.count - 1 ? 1 : 0.4))
                    .frame(width: 5, height: max(5, 34 * (value ?? 0) / 100))
            }
        }
        .frame(height: 34, alignment: .bottom)
    }
}

struct SubscoreRow: View {
    let kind: SubscoreKind
    let score: DayScore

    var body: some View {
        let value = score.subscores[kind]
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label { Text(kind.title) } icon: { Image(systemName: kind.symbol).foregroundStyle(kind.color) }
                Spacer()
                Text(value.map { "\(Int($0.rounded()))" } ?? "–").font(.headline.monospacedDigit())
            }
            ProgressView(value: value ?? 0, total: 100).tint(kind.color)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(value.map { "\(Int($0.rounded())) sur 100" } ?? "Pas de données")
    }
}

struct WaterRow: View {
    @Environment(AppModel.self) private var model
    @State private var tapCount = 0

    var body: some View {
        let goal = model.settings.waterGoalLiters
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline) {
                    TileTitle("Eau", symbol: "drop.fill", color: Theme.water)
                    Spacer()
                    Text("\(model.waterToday.french(2)) L sur \(goal.french(2)) L").font(.footnote).foregroundStyle(.secondary)
                }
                glasses(goal: goal)
            }
            .accessibilityElement(children: .combine)
            Button {
                tapCount += 1
                Task { await model.addWater(0.25) }
            } label: {
                Image(systemName: "plus").font(.title3.weight(.bold)).foregroundStyle(.black)
                    .frame(width: 46, height: 46)
                    .background(Theme.water.gradient, in: .circle)
            }
            .buttonStyle(PressableStyle())
            .accessibilityLabel("Ajouter 25 centilitres d'eau")
            .accessibilityIdentifier("addWater")
        }
        .sensoryFeedback(.success, trigger: tapCount)
    }

    /// Un segment par verre de 25 cl.
    private func glasses(goal: Double) -> some View {
        let count = max(1, Int((goal / 0.25).rounded(.up)))
        return HStack(spacing: 4) {
            ForEach(0..<count, id: \.self) { index in
                let fill = (model.waterToday / 0.25 - Double(index)).clamped(0...1)
                Capsule().fill(Theme.water.opacity(0.2 + 0.8 * fill)).frame(height: 12)
            }
        }
        .animation(.snappy, value: model.waterToday)
        .accessibilityHidden(true)
    }
}
