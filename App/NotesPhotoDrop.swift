import SwiftUI

/// The one-time drop for a newly attached note photo: falls from the upper
/// right, tilts past upright, and settles with a spring. Reduce Motion keeps
/// the settled tile still.
struct NotesPhotoDrop: ViewModifier {
  var isNew: Bool
  var trigger: Int
  var reduceMotion: Bool

  func body(content: Content) -> some View {
    content.keyframeAnimator(initialValue: Motion(), trigger: trigger) { view, motion in
      view
        .offset(x: reduceMotion ? 0 : motion.x, y: reduceMotion ? 0 : motion.y)
        .scaleEffect(reduceMotion ? 1 : motion.scale)
        .rotationEffect(.degrees(reduceMotion ? 0 : motion.rotation))
    } keyframes: { _ in
      KeyframeTrack(\.x) {
        MoveKeyframe(70)
        CubicKeyframe(0, duration: 0.35)
      }
      KeyframeTrack(\.y) {
        MoveKeyframe(-90)
        CubicKeyframe(0, duration: 0.35)
      }
      KeyframeTrack(\.scale) {
        MoveKeyframe(1.35)
        CubicKeyframe(1, duration: 0.35)
      }
      KeyframeTrack(\.rotation) {
        MoveKeyframe(16)
        CubicKeyframe(-5, duration: 0.35)
        SpringKeyframe(0, duration: 0.3, spring: .bouncy)
      }
    }
  }

  private struct Motion {
    var x = 0.0
    var y = 0.0
    var scale = 1.0
    var rotation = 0.0
  }
}
