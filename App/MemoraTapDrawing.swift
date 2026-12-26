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
  @State private var playTask: Task<Void, Never>?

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
    .onChange(of: trigger) { _, _ in
      play()
    }
    .onDisappear {
      playTask?.cancel()
      playTask = nil
      start = nil
    }
    .accessibilityHidden(true)
  }

  private func play() {
    guard !reduceMotion, let drawing = MemoraLiveDrawing.named(name) else { return }
    playTask?.cancel()
    start = .now.addingTimeInterval(delay)
    playTask = Task { @MainActor in
      try? await Task.sleep(for: .seconds(delay + drawing.period))
      guard !Task.isCancelled else { return }
      start = nil
      playTask = nil
    }
  }
}
