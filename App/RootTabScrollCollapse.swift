import Foundation

/// Pure movement rules for the collapsing root footer. Keeping the mapping
/// independent makes the edge cases (top, bottom bounce, short lists, settling)
/// testable without a scroll view.
enum RootTabScrollCollapse {
  static let distance: CGFloat = 90
  static let topRevealDistance: CGFloat = 8
  static let minimumScrollableDistance: CGFloat = distance * 2
  static let settleDuration: TimeInterval = 0.25

  /// SwiftUI's ScrollGeometry reports the container height without its
  /// content insets, so the scrollable travel of `distanceFromTop` is the
  /// content height minus that container height.
  static func maxDistance(contentHeight: CGFloat, containerHeight: CGFloat) -> CGFloat {
    max(0, contentHeight - containerHeight)
  }

  static func canCollapse(maxDistance: CGFloat) -> Bool {
    maxDistance >= minimumScrollableDistance
  }

  /// Returns nil when the movement belongs to the bottom rubber-band and must
  /// not change the footer's state, or while scrolling a short list below the top.
  static func progress(
    current: CGFloat,
    delta: CGFloat,
    distanceFromTop: CGFloat,
    previousDistance: CGFloat?,
    maxDistance: CGFloat,
    canCollapse: Bool? = nil
  ) -> CGFloat? {
    if distanceFromTop <= topRevealDistance { return 0 }
    guard canCollapse ?? Self.canCollapse(maxDistance: maxDistance) else { return 0 }
    guard abs(delta) > 0.0001 else { return nil }
    if distanceFromTop > maxDistance || (previousDistance ?? distanceFromTop) > maxDistance {
      return nil
    }
    let updated = current + delta / distance
    return min(max(updated, 0), 1)
  }

  /// At the top or when the list is too short to collapse, the footer returns
  /// to its expanded state regardless of what caused the scroll change.
  /// During one gesture the answer to "is the list long enough" is fixed: a
  /// lazy list keeps changing its estimated height while it scrolls, and near
  /// the limit the footer would go in and out with it.
  static func shouldRestore(distanceFromTop: CGFloat, maxDistance: CGFloat, canCollapse: Bool? = nil) -> Bool {
    distanceFromTop <= topRevealDistance || !(canCollapse ?? Self.canCollapse(maxDistance: maxDistance))
  }

  static func settleTarget(for progress: CGFloat) -> CGFloat {
    progress >= 0.5 ? 1 : 0
  }

  /// The capture plus must be gone before the composer background grows into
  /// its slot, otherwise the two glass surfaces overlap during the collapse.
  static func captureOpacity(progress: CGFloat, extensionWidth: CGFloat, gap: CGFloat) -> CGFloat {
    let clamped = min(max(progress, 0), 1)
    guard extensionWidth > 0, gap > 0 else { return 1 - clamped }
    let overlapStart = min(1, gap / extensionWidth)
    guard overlapStart > 0 else { return 0 }
    return max(0, 1 - clamped / overlapStart)
  }
}
