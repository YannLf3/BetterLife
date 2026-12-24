import Foundation

/// Fichiers de la sauvegarde automatique, dans un dossier choisi par l'utilisateur.
public enum AutoBackup {
    static let prefix = "BetterLife-auto-"
    static let kept = 8
    public static let interval: TimeInterval = 7 * 86_400

    public static func isDue(last: Date?, now: Date = .now) -> Bool {
        last.map { now.timeIntervalSince($0) >= interval || $0 > now } ?? true
    }

    /// L'heure est dans le nom : une réinstallation n'écrase jamais une sauvegarde du même jour.
    public static func fileName(_ date: Date = .now) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd-HHmmss"
        return "\(prefix)\(formatter.string(from: date)).json"
    }

    /// Fichiers à supprimer : les plus anciens des nôtres, jamais un autre fichier du dossier.
    static func outdated(_ names: [String]) -> [String] {
        let ours = names.filter { $0.wholeMatch(of: /BetterLife-auto-\d{4}-\d{2}-\d{2}-\d{6}\.json/) != nil }.sorted()
        return Array(ours.dropLast(kept))
    }

    /// Écrit la sauvegarde, vérifie qu'elle se relit, puis retire les plus anciennes.
    public static func write(_ data: Data, to folder: URL, date: Date = .now) throws {
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        let file = folder.appending(path: fileName(date))
        var coordinationError: NSError?
        var result: Result<Void, Error> = .success(())
        NSFileCoordinator().coordinate(writingItemAt: file, options: .forReplacing, error: &coordinationError) { url in
            result = Result {
                try data.write(to: url, options: .atomic)
                _ = try Backup.decode(Data(contentsOf: url))
            }
        }
        if let coordinationError { throw coordinationError }
        try result.get()
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in outdated(names) { try? FileManager.default.removeItem(at: folder.appending(path: name)) }
    }
}
