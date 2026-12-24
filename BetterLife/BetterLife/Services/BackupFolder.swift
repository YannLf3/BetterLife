import BetterLifeKit
import Foundation
import Observation

/// Dossier choisi pour la sauvegarde automatique. Propre à cet iPhone : jamais exporté avec les réglages.
@Observable
final class BackupFolder {
    private(set) var name: String?
    private(set) var lastDate: Date?
    private(set) var lastError: String?
    private(set) var isWriting = false
    @ObservationIgnored private var hasWarned = false
    @ObservationIgnored private let defaults: UserDefaults

    private enum Key { static let bookmark = "backupBookmark", name = "backupFolderName", date = "backupLastDate", chosen = "backupChosenDate" }

    var isEnabled: Bool { name != nil }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        name = defaults.string(forKey: Key.name)
        lastDate = defaults.object(forKey: Key.date) as? Date
    }

    func choose(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        defaults.set(try url.bookmarkData(), forKey: Key.bookmark)
        defaults.set(url.lastPathComponent, forKey: Key.name)
        defaults.set(Date.now, forKey: Key.chosen)
        defaults.removeObject(forKey: Key.date)
        name = url.lastPathComponent
        lastDate = nil
        lastError = nil
        hasWarned = false
    }

    /// Les fichiers déjà écrits restent dans le dossier.
    func stop() {
        [Key.bookmark, Key.name, Key.date, Key.chosen].forEach(defaults.removeObject)
        name = nil
        lastDate = nil
        lastError = nil
    }

    func write(_ data: Data) async {
        guard !isWriting, let bookmark = defaults.data(forKey: Key.bookmark) else { return }
        isWriting = true
        defer { isWriting = false }
        do {
            // Hors du fil principal : un dossier iCloud peut faire attendre.
            let renewed = try await Task.detached { () -> Data? in
                var isStale = false
                let folder = try URL(resolvingBookmarkData: bookmark, bookmarkDataIsStale: &isStale)
                try AutoBackup.write(data, to: folder)
                guard isStale else { return nil }
                let access = folder.startAccessingSecurityScopedResource()
                defer { if access { folder.stopAccessingSecurityScopedResource() } }
                return try? folder.bookmarkData()
            }.value
            guard isEnabled else { return } // désactivée pendant l'écriture
            if let renewed { defaults.set(renewed, forKey: Key.bookmark) }
            lastDate = .now
            lastError = nil
            defaults.set(lastDate, forKey: Key.date)
        } catch {
            lastError = "La dernière sauvegarde a échoué. Choisis à nouveau le dossier. (\(error.localizedDescription))"
        }
    }

    /// Une seule alerte par lancement, si rien n'a pu être sauvegardé depuis deux semaines.
    func lateWarning(now: Date = .now) -> String? {
        guard lastError != nil, !hasWarned, let reference = lastDate ?? defaults.object(forKey: Key.chosen) as? Date,
              now.timeIntervalSince(reference) > 14 * 86_400 else { return nil }
        hasWarned = true
        return "Aucune sauvegarde automatique depuis plus de deux semaines. Vérifie le dossier dans Réglages."
    }
}
