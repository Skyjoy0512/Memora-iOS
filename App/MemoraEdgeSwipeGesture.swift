import UIKit

/// Leading-edge pan used where SwiftUI's hidden back button leaves the native
/// interactive pop recognizer inert on plain pushes. The owning coordinator
/// gates the start point and forwards a completed swipe to SwiftUI's dismiss.
final class MemoraEdgeSwipeGesture: UIPanGestureRecognizer {
  var translationX: CGFloat {
    guard let view else { return 0 }
    return translation(in: view).x
  }

  var velocityX: CGFloat {
    guard let view else { return 0 }
    return velocity(in: view).x
  }

  func beganAtLeadingEdge(within limit: CGFloat = 28) -> Bool {
    guard let view else { return false }
    let movement = translation(in: view)
    let location = location(in: view)
    let start = CGPoint(x: location.x - movement.x, y: location.y - movement.y)
    return start.x <= limit && movement.x > 0 && abs(movement.x) >= abs(movement.y)
  }
}
