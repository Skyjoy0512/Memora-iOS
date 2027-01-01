import SwiftUI
import UIKit

/// A horizontal-only row pan. SwiftUI's `DragGesture` inside a `ScrollView`
/// took the touch away from vertical scrolling on iOS 27, so the row swipe
/// uses a UIKit recognizer that refuses to begin until the finger moves
/// sideways. Vertical drags stay with the scroll view.
struct MemoraHorizontalSwipeGesture: UIGestureRecognizerRepresentable {
  var onChanged: (CGFloat) -> Void
  var onEnded: (CGFloat) -> Void
  var onCancelled: () -> Void

  func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

  func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
    let pan = UIPanGestureRecognizer()
    pan.maximumNumberOfTouches = 1
    pan.cancelsTouchesInView = false
    pan.delegate = context.coordinator
    return pan
  }

  func updateUIGestureRecognizer(_ recognizer: UIPanGestureRecognizer, context: Context) {}

  func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
    guard let view = recognizer.view else { return }
    let translation = recognizer.translation(in: view).x
    switch recognizer.state {
    case .began, .changed:
      onChanged(translation)
    case .ended:
      onEnded(translation)
    case .cancelled, .failed:
      onCancelled()
    default:
      break
    }
  }

  final class Coordinator: NSObject, UIGestureRecognizerDelegate {
    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
      guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
            let view = pan.view else { return false }
      let translation = pan.translation(in: view)
      if translation == .zero {
        let velocity = pan.velocity(in: view)
        return abs(velocity.x) > abs(velocity.y)
      }
      return abs(translation.x) > abs(translation.y)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
      otherGestureRecognizer.view is UIScrollView
    }
  }
}
