import Foundation

/// Eau du jour, lisible par les widgets.
public struct WaterSnapshot: Codable, Equatable, Sendable {
    public var day: Date
    public var liters: Double
    public var goal: Double
    public var isDemo: Bool

    public init(day: Date, liters: Double, goal: Double, isDemo: Bool) {
        self.day = day
        self.liters = liters
        self.goal = goal
        self.isDemo = isDemo
    }
}

/// Verres ajoutés depuis un widget. Un widget n'écrit pas dans Santé : il dépose un petit fichier,
/// que l'app enregistre dans Santé à son prochain réveil. Un fichier par verre : aucun conflit possible.
public enum PendingWater {
    public struct Glass: Codable, Equatable, Sendable, Identifiable {
        public var id = UUID()
        public var date = Date.now
        public var liters: Double

        public init(liters: Double) { self.liters = liters }
    }

    public static var folder: URL { AppGroup.containerURL.appending(path: "pending-water") }

    public static func add(_ glass: Glass, in folder: URL = folder) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(glass).write(to: folder.appending(path: "\(glass.id.uuidString).json"), options: .atomic)
    }

    public static func all(in folder: URL = folder) -> [Glass] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { try? JSONDecoder().decode(Glass.self, from: Data(contentsOf: $0)) }.sorted { $0.date < $1.date }
    }

    public static func remove(_ glass: Glass, in folder: URL = folder) {
        try? FileManager.default.removeItem(at: folder.appending(path: "\(glass.id.uuidString).json"))
    }

    /// Total à afficher : ce que Santé connaît, plus les verres en attente.
    public static func total(snapshot: WaterSnapshot?, now: Date = .now, in folder: URL = folder, calendar: Calendar = .betterLife) -> Double {
        let today = calendar.startOfDay(for: now)
        let known = snapshot.map { calendar.startOfDay(for: $0.day) == today ? $0.liters : 0 } ?? 0
        return known + all(in: folder).filter { calendar.startOfDay(for: $0.date) == today }.reduce(0) { $0 + $1.liters }
    }
}
