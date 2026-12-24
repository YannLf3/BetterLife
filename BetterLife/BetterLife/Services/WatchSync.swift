import BetterLifeKit
import Foundation
import WatchConnectivity

/// Côté iPhone : envoie l'état à la montre et reçoit ses événements.
final class WatchSync: NSObject, WCSessionDelegate {
    var onEvent: ((WatchEvent) -> Void)?
    private var pending: Data?
    private var pendingScore: DayScore?
    private var lastComplicationScore: DayScore?

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func send(_ payload: WatchPayload) throws {
        pending = try JSONEncoder().encode(payload)
        pendingScore = payload.snapshot?.score
        flush()
    }

    private func flush() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled, let pending else { return }
        do {
            try session.updateApplicationContext(["payload": pending])
            // Réveille la montre pour la complication. Budget de 50 par jour :
            // seulement si le score a changé.
            if session.isComplicationEnabled, let pendingScore, pendingScore != lastComplicationScore {
                session.transferCurrentComplicationUserInfo(["payload": pending])
                lastComplicationScore = pendingScore
            }
            self.pending = nil
        } catch {
            // Gardé en attente : renvoyé au prochain changement d'état ou de données.
        }
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        Task { @MainActor in self.flush() }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.flush() }
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// Changement de montre : on réactive pour la nouvelle.
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        guard let data = userInfo["event"] as? Data, let event = try? JSONDecoder().decode(WatchEvent.self, from: data) else { return }
        Task { @MainActor in self.onEvent?(event) }
    }
}
