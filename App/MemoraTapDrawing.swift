import SwiftUI

/// An icon that answers a tap: it plays once each time `trigger` changes and
/// then gives way to the ordinary icon. The tap itself never waits for it.
struct MemoraTapDrawing<Rest: View>: View {
  var name: String
  var size: CGFloat
  var trigger: Int
  /// Lets the glass lens reach the icon first.
  var delay: Double = 0
  @ViewBuilder var rest: Rest

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start: Date?

  var body: some View {
    ZStack {
      if let start, let drawing = MemoraLiveDrawing.named(name) {
        TimelineView(.animation) { context in
          Canvas { canvas, canvasSize in
            // The paper and the hop may leave the icon's square a little.
            let edge = canvasSize.width - size
            var ink = canvas
            ink.translateBy(x: edge / 2, y: edge / 2)
            drawing.draw(in: ink, size: CGSize(width: size, height: size),
                         elapsed: min(drawing.period - 0.001, max(0, context.date.timeIntervalSince(start))))
          }
        }
        .frame(width: size * 1.6, height: size * 1.6)
      } else {
        rest
      }
    }
    .frame(width: size, height: size)
    .task(id: trigger) {
      guard trigger > 0, !reduceMotion, let drawing = MemoraLiveDrawing.named(name) else { return }
      start = .now.addingTimeInterval(delay)
      try? await Task.sleep(for: .seconds(delay + drawing.period))
      if !Task.isCancelled { start = nil }
    }
    .accessibilityHidden(true)
  }
}
