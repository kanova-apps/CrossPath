import UIKit

@MainActor
enum CrossPathHaptics {
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
    static func queued() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}
