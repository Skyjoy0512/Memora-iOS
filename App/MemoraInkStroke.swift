import SwiftUI

/// One pen gesture, drawn from its first point to `progress`. The numbers live
/// in `MemoraInkPaths`; nothing here redraws or rounds them.
struct MemoraInkStroke: Shape {
  var gesture: MemoraInkGesture
  var progress: Double

  var animatableData: Double {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    guard progress > 0 else { return Path() }
    let size = gesture.canvas
    let scale = min(rect.width / size.width, rect.height / size.height)
    let origin = CGPoint(x: rect.midX - size.width * scale / 2, y: rect.midY - size.height * scale / 2)
    return Path(MemoraHandPath.cgPath(gesture.numbers, scale: scale / MemoraInkGesture.unit))
      .trimmedPath(from: 0, to: min(1, progress))
      .offsetBy(dx: origin.x, dy: origin.y)
  }
}
