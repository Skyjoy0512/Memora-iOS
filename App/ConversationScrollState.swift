import Foundation

/// The conversation never moves by itself while an answer grows. This only
/// decides when the round arrow is offered and when a keyboard that covers the
/// last line should be cleared.
struct ConversationScrollState: Equatable {
  /// More than this much content below the screen offers the arrow.
  static let jumpDistance = 80.0

  private(set) var showsJump = false
  private var previous: Viewport?

  struct Viewport: Equatable {
    var offset: Double
    var height: Double
    var contentHeight: Double
    var bottomInset: Double = 0

    /// The scroll content includes the bottom safe-area clearance, and the
    /// viewport already ends above it, so the clearance is not continuation.
    var distanceToLatest: Double { contentHeight - offset - height - bottomInset }
    var visibleHeight: Double { height - bottomInset }
  }

  /// Returns true only when the visible area shrank (the keyboard opened) while
  /// the person was reading the last line, so that line stays in view. Growing
  /// content always returns false.
  mutating func update(_ viewport: Viewport, isUserDriven: Bool, isAnswering: Bool = false,
                       suppressJump: Bool = false) -> Bool {
    guard [viewport.offset, viewport.height, viewport.contentHeight, viewport.bottomInset].allSatisfy(\.isFinite) else {
      return false
    }
    let old = previous
    previous = viewport
    if !suppressJump { showsJump = viewport.distanceToLatest > Self.jumpDistance }
    guard let old, !isUserDriven, !isAnswering else { return false }
    return viewport.visibleHeight < old.visibleHeight - 1
      && viewport.contentHeight == old.contentHeight
      && old.distanceToLatest <= Self.jumpDistance
  }

  /// A jump to the end is in progress; the arrow stays out of the way.
  mutating func collapseJump() { showsJump = false }
}
