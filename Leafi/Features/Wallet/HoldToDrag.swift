import SwiftUI
import UIKit

/// Hold a card, then drag it: iOS's own long press, wired into SwiftUI. Unlike a SwiftUI gesture on
/// a scroll view's content, it lets the scroll view keep drags that start on the card: move right
/// away and the page scrolls (or pulls to refresh); hold still for `minimumDuration` and the same
/// touch picks the card up and reports how far it has moved.
struct HoldToDrag: UIGestureRecognizerRepresentable {
    var minimumDuration: TimeInterval = 0.35
    var isEnabled = true
    var onBegan: () -> Void
    /// Vertical distance moved since the card was picked up.
    var onChanged: (CGFloat) -> Void
    var onEnded: () -> Void

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var startY: CGFloat = 0

        // The card's own tap (its Button) mustn't keep the hold from starting.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let recognizer = UILongPressGestureRecognizer()
        recognizer.minimumPressDuration = minimumDuration
        // A little give before the hold counts as a move (and the page scrolls instead).
        recognizer.allowableMovement = 10
        recognizer.delegate = context.coordinator
        return recognizer
    }

    func updateUIGestureRecognizer(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        recognizer.minimumPressDuration = minimumDuration
        recognizer.isEnabled = isEnabled
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let y = context.converter.location(in: .global).y
        switch recognizer.state {
        case .began:
            context.coordinator.startY = y
            onBegan()
        case .changed:
            onChanged(y - context.coordinator.startY)
        case .ended, .cancelled, .failed:
            onEnded()
        default:
            break
        }
    }
}
