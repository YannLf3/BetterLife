import SwiftUI

// Vues des widgets, dans le package pour pouvoir les vérifier hors d'une extension.

public extension ScoreSnapshot {
    /// Le score affiché date d'un autre jour : on le dit au lieu de laisser croire qu'il est à jour.
    func staleLabel(at date: Date) -> String? {
        let days = Calendar.betterLife.daysBetween(score.day, date)
        return days <= 0 ? nil : days == 1 ? "Hier" : "Il y a \(days) j"
    }

    func caption(at date: Date) -> String {
        [isDemo ? "DÉMO" : nil, staleLabel(at: date)].compactMap { $0 }.joined(separator: " · ")
    }
}

public struct SmallScoreView: View {
    let snapshot: ScoreSnapshot?
    let date: Date
    public init(snapshot: ScoreSnapshot?, date: Date) { self.snapshot = snapshot; self.date = date }

    public var body: some View {
        VStack(spacing: 6) {
            ScoreBloom(score: snapshot?.score)
            let caption = snapshot?.caption(at: date) ?? "Ouvre l'app"
            Text(caption.isEmpty ? "Forme" : caption).font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }
    }
}

public struct MediumScoreView: View {
    let snapshot: ScoreSnapshot?
    let date: Date
    public init(snapshot: ScoreSnapshot?, date: Date) { self.snapshot = snapshot; self.date = date }

    public var body: some View {
        HStack(spacing: 18) {
            SmallScoreView(snapshot: snapshot, date: date).frame(width: 104)
            VStack(spacing: 7) {
                ForEach(SubscoreKind.allCases) { kind in
                    let value = snapshot?.score.subscores[kind]
                    HStack(spacing: 6) {
                        Image(systemName: kind.symbol).font(.caption2).foregroundStyle(kind.color).frame(width: 16)
                        bar(value ?? 0, color: kind.color)
                        Text(value.map { "\(Int($0.rounded()))" } ?? "–").font(.caption.monospacedDigit()).frame(width: 26, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(kind.title) : \(value.map { "\(Int($0.rounded())) sur 100" } ?? "pas de données")")
                }
                trend
            }
        }
    }

    private func bar(_ value: Double, color: Color) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                Capsule().fill(color).frame(width: proxy.size.width * value / 100)
            }
        }
        .frame(height: 6)
    }

    /// Tendance sur 7 jours. Un jour sans score reste un simple trait gris.
    private var trend: some View {
        HStack(alignment: .bottom, spacing: 5) {
            ForEach(snapshot?.trend ?? []) { point in
                RoundedRectangle(cornerRadius: 2)
                    .fill(point.total == nil ? AnyShapeStyle(.quaternary) : AnyShapeStyle(DayScore.color(for: point.total)))
                    .frame(height: max(3, 26 * (point.total ?? 0) / 100))
            }
        }
        .frame(height: 26, alignment: .bottom)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Tendance sur 7 jours")
    }
}

/// Complication rectangulaire : score, jauge et sous-score le plus faible.
public struct RectangularScoreView: View {
    let snapshot: ScoreSnapshot?
    let date: Date
    public init(snapshot: ScoreSnapshot?, date: Date) { self.snapshot = snapshot; self.date = date }

    public var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let snapshot {
                let caption = snapshot.caption(at: date)
                HStack {
                    Text("Forme").font(.headline)
                    Text(caption).font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    Text(snapshot.score.total.map { "\(Int($0.rounded()))" } ?? "–").font(.headline.monospacedDigit())
                }
                ProgressView(value: snapshot.score.total ?? 0, total: 100).tint(DayScore.color(for: snapshot.score.total))
                if snapshot.score.status == .calibrating {
                    Text("Calibration \(snapshot.score.calibrationDays)/\(ScoreEngine.calibrationTarget) jours").font(.caption2)
                } else if let weakest = snapshot.score.weakest {
                    Label("\(weakest.kind.title) \(Int(weakest.value.rounded()))", systemImage: weakest.kind.symbol).font(.caption2)
                }
            } else {
                Text("BetterLife").font(.headline)
                Text("Ouvre l'app sur l'iPhone").font(.caption2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Une ligne au-dessus de l'heure, sur l'écran verrouillé.
public struct InlineScoreView: View {
    let snapshot: ScoreSnapshot?
    let date: Date
    public init(snapshot: ScoreSnapshot?, date: Date) { self.snapshot = snapshot; self.date = date }

    public var body: some View {
        let total = snapshot?.score.total.map { "\(Int($0.rounded()))" } ?? "–"
        let caption = snapshot?.caption(at: date) ?? ""
        Label("Forme \(total)\(caption.isEmpty ? "" : " · \(caption)")", systemImage: "gauge.with.needle")
    }
}

public struct CircularScoreView: View {
    let snapshot: ScoreSnapshot?
    let date: Date
    public init(snapshot: ScoreSnapshot?, date: Date) { self.snapshot = snapshot; self.date = date }

    public var body: some View {
        let isStale = snapshot?.staleLabel(at: date) != nil
        Gauge(value: snapshot?.score.total ?? 0, in: 0...100) {
            Image(systemName: isStale ? "clock" : "gauge.with.needle")
        } currentValueLabel: {
            Text(snapshot?.score.total.map { "\(Int($0.rounded()))" } ?? "–")
        }
        .gaugeStyle(.accessoryCircular)
        .tint(DayScore.color(for: snapshot?.score.total))
        .accessibilityLabel(snapshot?.score.accessibilityText ?? "Pas encore de score")
    }
}
