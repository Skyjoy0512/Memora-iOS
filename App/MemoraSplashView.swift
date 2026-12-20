import SwiftUI

/// The launch motion from the approved Figma timeline: the full six-bar mark
/// and its circle on the system background. It is a hand-off overlay, not a
/// gate; the app root is already mounted underneath.
struct MemoraSplashView: View {
  /// DEBUG screenshot hook: draw one timeline position instead of racing the
  /// launch. Nil follows the real clock.
  var previewTime: TimeInterval? = nil
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.colorScheme) private var colorScheme
  @State private var startedAt = Date.now
  @State private var isPaused = false

  private let timeline = MemoraSplashTimeline()

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 60,
      paused: reduceMotion || isPaused || previewTime != nil)) { context in
      let elapsed = previewTime ?? (reduceMotion ? MemoraSplashTimeline.period
        : max(0, context.date.timeIntervalSince(startedAt)))
      Canvas { graphics, size in
        draw(timeline.state(at: elapsed), in: &graphics, size: size)
      }
      .frame(width: MemoraBrandTokens.launchSymbolWidth,
             height: MemoraBrandTokens.height(forWidth: MemoraBrandTokens.launchSymbolWidth))
      // The frame places the mark 27 pt above the screen centre.
      .offset(y: -27)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(colorScheme == .dark ? Color.black : Color.white)
    .ignoresSafeArea()
    .accessibilityHidden(true)
    .onAppear { startedAt = .now }
    .task {
      try? await Task.sleep(for: .seconds(MemoraSplashTimeline.period))
      isPaused = true
    }
  }

  private func draw(_ state: MemoraSplashTimeline.State,
                    in context: inout GraphicsContext, size: CGSize) {
    let scale = min(size.width / MemoraBrandTokens.symbolWidth,
                    size.height / MemoraBrandTokens.symbolHeight)
    let origin = CGPoint(
      x: (size.width - MemoraBrandTokens.symbolWidth * scale) / 2,
      y: (size.height - MemoraBrandTokens.symbolHeight * scale) / 2)
    func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
      CGRect(x: origin.x + x * scale, y: origin.y + y * scale,
             width: width * scale, height: height * scale)
    }

    let ink = colorScheme == .dark ? Color.white : Color.black
    var circleContext = context
    if state.circleBlur > 0.01 {
      circleContext.addFilter(.blur(radius: state.circleBlur))
    }
    circleContext.opacity = state.circleOpacity
    circleContext.fill(Path(ellipseIn: rect(432, 0, 120, 120)), with: .color(ink))

    let leftHeight = 120 * CGFloat(state.leftScale)
    var leftContext = context
    leftContext.opacity = state.leftOpacity
    leftContext.fill(Path(rect(0, (120 - leftHeight) / 2, 50, leftHeight)), with: .color(ink))
    leftContext.fill(Path(rect(70, (120 - leftHeight) / 2, 50, leftHeight)), with: .color(ink))

    let middleWidth = 120 * CGFloat(state.middleScale)
    var middleContext = context
    middleContext.opacity = state.middleOpacity
    middleContext.fill(
      Path(rect(144 + (120 - middleWidth) / 2, 0, middleWidth, 50)), with: .color(ink))
    middleContext.fill(
      Path(rect(144 + (120 - middleWidth) / 2, 70, middleWidth, 50)), with: .color(ink))

    let rightHeight = 120 * CGFloat(state.rightScale)
    var rightContext = context
    rightContext.opacity = state.rightOpacity
    rightContext.fill(Path(rect(288, (120 - rightHeight) / 2, 50, rightHeight)), with: .color(ink))
    rightContext.fill(Path(rect(358, (120 - rightHeight) / 2, 50, rightHeight)), with: .color(ink))
  }
}
