import Foundation

/// Pure movement rules for the collapsing root footer. Keeping the mapping
/// independent makes the edge cases (top, bottom bounce, short lists, settling)
/// testable without a scroll view.
enum RootTabScrollCollapse {
  static let distance: CGFloat = 90
  static let topRevealDistance: CGFloat = 8
  static let minimumScrollableDistance: CGFloat = distance * 2
  static let settleDuration: TimeInterval = 0.25

  static func canCollapse(maxDistance: CGFloat) -> Bool {
    maxDistance >= minimumScrollableDistance
  }

  /// Returns nil when the movement belongs to the bottom rubber-band and must
  /// not change the footer's state.
  static func progress(
    current: CGFloat,
    delta: CGFloat,
    distanceFromTop: CGFloat,
    previousDistance: CGFloat?,
    maxDistance: CGFloat
  ) -> CGFloat? {
    if distanceFromTop <= topRevealDistance { return 0 }
    guard canCollapse(maxDistance: maxDistance) else { return 0 }
    guard abs(delta) > 0.0001 else { return nil }
    if distanceFromTop > maxDistance || (previousDistance ?? distanceFromTop) > maxDistance {
      return nil
    }
    let updated = current + delta / distance
    return min(max(updated, 0), 1)
  }

  static func settleTarget(for progress: CGFloat) -> CGFloat {
    progress >= 0.5 ? 1 : 0
  }
}
