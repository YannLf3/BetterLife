import Foundation

/// Identifiants partagés entre toutes les cibles.
public enum AppGroup {
    public static let identifier = "group.com.yannleflohic.BetterLife"

    /// Dossier partagé app + widgets (sur un même appareil).
    /// Repli sur le dossier Documents si l'App Group n'est pas disponible (tests sur Mac).
    public static var containerURL: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier)
            ?? URL.documentsDirectory
    }
}
