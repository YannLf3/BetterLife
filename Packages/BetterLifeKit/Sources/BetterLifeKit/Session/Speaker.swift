#if os(iOS) || os(watchOS)
import AVFoundation

/// Annonces vocales en français. Baisse la musique pendant l'annonce, puis la rétablit.
@MainActor
final class Speaker: NSObject, AVSpeechSynthesizerDelegate {
    // Le protocole du délégué est Sendable, mais l'objet n'est utilisé que sur le fil principal.
    private nonisolated(unsafe) let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    private var pending: Task<Void, Never>?

    func say(_ text: String) {
        pending?.cancel()
        synthesizer.stopSpeaking(at: .immediate)
        pending = Task {
            // Activer la session audio peut bloquer un instant : hors du fil principal.
            await Task.detached {
                try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt, options: [.duckOthers])
                try? AVAudioSession.sharedInstance().setActive(true)
            }.value
            if !Task.isCancelled { speak(text) }
        }
    }

    private func speak(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "fr-FR")
        synthesizer.speak(utterance)
    }

    func stop() {
        pending?.cancel()
        synthesizer.stopSpeaking(at: .immediate)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard !self.synthesizer.isSpeaking else { return }
            await Task.detached { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }.value
        }
    }
}
#endif
