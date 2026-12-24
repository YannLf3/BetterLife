import Foundation

/// Compare le score à la forme réellement ressentie, et propose d'autres poids si c'est vraiment mieux.
public enum ScoreTuner {
    public static let minimumDays = 21
    /// Seules les réponses récentes comptent : on change avec le temps.
    static let maximumDays = 120

    public enum Outcome: Equatable, Sendable {
        case needsMoreDays(Int)
        /// Toutes les réponses (ou tous les scores) se ressemblent : rien à comparer.
        case noVariation
        /// `match` : accord entre score et ressenti, de -1 à 1.
        case keep(match: Double)
        case suggest(ScoreWeights, match: Double, newMatch: Double)
    }

    private struct Sample { var parts: [Double?]; var rating: Double }

    public static func evaluate(scores: [DayScore], checkIns: [Date: Int], weights: ScoreWeights) -> Outcome {
        let samples = scores.suffix(400).compactMap { score -> Sample? in
            guard score.total != nil, let rating = checkIns[score.day] else { return nil }
            return Sample(parts: SubscoreKind.allCases.map { score.subscores[$0] }, rating: Double(rating))
        }.suffix(maximumDays).map { $0 }
        guard samples.count >= minimumDays else { return .needsMoreDays(samples.count) }
        let kinds = SubscoreKind.allCases
        let sum = kinds.reduce(0) { $0 + max(0, weights[$1]) }
        guard sum > 0 else { return .noVariation }
        let current = kinds.map { max(0, weights[$0]) / sum * 100 }
        let ratings = samples.map(\.rating)
        guard let match = correlation(samples.map { total($0, current) }, ratings) else { return .noVariation }

        // Chaque jour est prédit par des poids choisis SANS ce jour : sinon, on se féliciterait d'avoir appris par cœur.
        let folds = 5
        var predictions = Array(repeating: 0.0, count: samples.count)
        for fold in 0..<folds {
            let train = samples.enumerated().filter { $0.offset % folds != fold }.map(\.element)
            let tuned = blend(current, best(train) ?? current)
            for index in samples.indices where index % folds == fold { predictions[index] = total(samples[index], tuned) }
        }
        guard let newMatch = correlation(predictions, ratings), newMatch >= match + 0.05, newMatch >= 0.2, let final = best(samples) else {
            return .keep(match: match)
        }
        var suggestion = ScoreWeights()
        for (kind, value) in zip(kinds, blend(current, final)) { suggestion[kind] = value.rounded() }
        return .suggest(suggestion, match: match, newMatch: newMatch)
    }

    /// Un sous-score absent est réparti sur les autres, comme dans `ScoreEngine`.
    private static func total(_ sample: Sample, _ weights: [Double]) -> Double {
        var value = 0.0, sum = 0.0
        for index in 0..<4 {
            guard let part = sample.parts[index] else { continue }
            value += part * weights[index]
            sum += weights[index]
        }
        return sum > 0 ? value / sum : 50
    }

    /// À mi-chemin entre les poids actuels et les meilleurs : on ajuste en douceur.
    private static func blend(_ a: [Double], _ b: [Double]) -> [Double] { zip(a, b).map { ($0 + $1) / 2 } }

    /// Toutes les répartitions par pas de 5 %. Aucun sous-score ne descend sous 5 %.
    private static let candidates: [[Double]] = {
        var result: [[Double]] = []
        for a in 1...17 { for b in 1...17 { for c in 1...17 where a + b + c <= 19 {
            result.append([a, b, c, 20 - a - b - c].map { Double($0 * 5) })
        } } }
        return result
    }()

    private static func best(_ samples: [Sample]) -> [Double]? {
        let ratings = samples.map(\.rating)
        return candidates.compactMap { weights in correlation(samples.map { total($0, weights) }, ratings).map { (weights, $0) } }
            .max { $0.1 < $1.1 }?.0
    }

    private static func correlation(_ x: [Double], _ y: [Double]) -> Double? {
        guard let meanX = x.mean, let meanY = y.mean else { return nil }
        var xy = 0.0, xx = 0.0, yy = 0.0
        for index in x.indices {
            let dx = x[index] - meanX, dy = y[index] - meanY
            xy += dx * dy; xx += dx * dx; yy += dy * dy
        }
        guard xx > 1e-9, yy > 1e-9 else { return nil }
        return xy / (xx * yy).squareRoot()
    }
}
