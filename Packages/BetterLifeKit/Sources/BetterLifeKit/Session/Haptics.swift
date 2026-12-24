#if os(iOS) || os(watchOS)
#if os(watchOS)
import WatchKit
#else
import UIKit
#endif

/// Mêmes repères au toucher sur la montre et sur l'iPhone.
@MainActor
public enum Haptics {
    public enum Kind { case start, stop, click, success }

    public static func play(_ kind: Kind) {
        #if os(watchOS)
        let type: WKHapticType = switch kind {
        case .start: .start
        case .stop: .stop
        case .click: .click
        case .success: .success
        }
        WKInterfaceDevice.current().play(type)
        #else
        switch kind {
        case .start: UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        case .stop: UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        case .click: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        case .success: UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
        #endif
    }
}
#endif
