import SwiftUI

/// Thinking: the pen writes the mark, then the line runs out from its start.
/// Reduce Motion shows the finished mark.
struct MemoraWritingMark: View {
  var width: CGFloat = 32
  var isAnimating = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @State private var start = Date.now

  private static let period: Double = 2.8

  private var height: CGFloat { width * MemoraMarkPath.lineSize.height / MemoraMarkPath.lineSize.width }

  var body: some View {
    let isActive = isAnimating && !reduceMotion && scenePhase == .active
    TimelineView(.animation(minimumInterval: 1 / 30, paused: !isActive)) { context in
      let range = isActive ? Self.range(at: context.date.timeIntervalSince(start)) : 0...1
      let scale = width / MemoraMarkPath.lineSize.width
      Path(MemoraHandPath.cgPath(MemoraMarkPath.line, scale: scale))
        .trimmedPath(from: range.lowerBound, to: range.upperBound)
        .stroke(MemoraPalette.textPrimary,
                style: StrokeStyle(lineWidth: MemoraMarkPath.lineWeight * scale, lineCap: .round, lineJoin: .round))
    }
    .frame(width: width, height: height)
    .onAppear { start = .now }
    .accessibilityHidden(true)
  }

  /// 0–48% write, 48–62% hold, 62–100% run out.
  static func range(at elapsed: Double) -> ClosedRange<CGFloat> {
    let phase = max(0, elapsed).truncatingRemainder(dividingBy: period) / period
    if phase < 0.48 { return 0...CGFloat(ease(phase / 0.48)) }
    if phase < 0.62 { return 0...1 }
    return CGFloat(ease((phase - 0.62) / 0.38))...1
  }

  private static func ease(_ value: Double) -> Double {
    let x = min(1, max(0, value))
    return x * x * (3 - 2 * x)
  }
}
