import CoreGraphics
import Foundation

/// Pure geometry and settle policy for the edge drawer.
///
/// Keeping the thresholds and axis lock here makes the gesture predictable and
/// testable: an interrupted or reversing swipe follows the finger, and a flick
/// carries its velocity through the spring instead of waiting for a fixed threshold.
enum SidebarDrawerMotion {
  enum Axis: Equatable {
    case horizontal
    case vertical
    case undecided
  }

  /// Locks the gesture once it is clearly horizontal or vertical. Vertical
  /// movement belongs to the list underneath, so the drawer stops tracking it.
  static func axis(translation: CGSize, locked: Axis?) -> Axis {
    if let locked, locked != .undecided { return locked }
    let horizontal = abs(translation.width)
    let vertical = abs(translation.height)
    guard horizontal > 8 || vertical > 8 else { return .undecided }
    return horizontal > vertical * 1.12 ? .horizontal : .vertical
  }

  static func offset(isOpen: Bool, translation: CGFloat, width: CGFloat) -> CGFloat {
    guard width > 0 else { return 0 }
    let base = isOpen ? width : 0
    return min(max(base + translation, 0), width)
  }

  /// A drag opens or closes when it crosses a third of the drawer or when the
  /// projected endpoint (velocity included) would clearly cross the midpoint.
  /// Reversing direction therefore stays where the finger finishes.
  static func shouldOpen(wasOpen: Bool, translation: CGFloat, predictedTranslation: CGFloat,
                         width: CGFloat) -> Bool {
    guard width > 0 else { return wasOpen }
    let travelled = wasOpen ? width + translation : translation
    let predicted = wasOpen ? width + predictedTranslation : predictedTranslation
    let threshold = width / 3
    let projectionThreshold = width * 0.5
    if wasOpen {
      let closing = translation < 0 || predictedTranslation < 0
      guard closing else { return true }
      // Closing means past one-third of the travel (or projected past halfway).
      return travelled >= width - threshold && predicted >= projectionThreshold
    }
    guard translation > 0 || predictedTranslation > 0 else { return false }
    return travelled >= threshold || predicted >= projectionThreshold
  }

  /// Maps the drag speed to the spring's normalized initial velocity. Keeping
  /// it bounded avoids a huge fling overshooting past the drawer stop.
  static func springVelocity(for gestureVelocity: CGFloat, width: CGFloat) -> Double {
    guard width > 0, gestureVelocity.isFinite else { return 0 }
    let normalized = Double(gestureVelocity / width)
    return min(max(normalized, -4), 4)
  }
}
