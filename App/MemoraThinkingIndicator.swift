import SwiftUI

/// The Ask AI thinking mark. The monochrome symbol keeps its exact geometry;
/// only a quiet opacity pulse is available while a reply is being formed.
struct MemoraThinkingIndicator: View {
  enum Motion: String, CaseIterable, Identifiable {
    case still
    case pulse

    var id: Self { self }

    static var animatedCases: [Self] { [.pulse] }

    var title: String {
      switch self {
      case .still: "静止"
      case .pulse: "静かなパルス"
      }
    }

    var detail: String {
      switch self {
      case .still: "正規のシンボルを動かさず、状態行だけが進みます。"
      case .pulse: "形状を保ったまま、線の濃淡だけが静かに変わります。"
      }
    }
  }

  var motion: Motion = .still
  var width: CGFloat = 32
  var isAnimating = true

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase

  private var canAnimate: Bool {
    isAnimating && !reduceMotion && scenePhase == .active
  }

  var body: some View {
    Group {
      if motion == .pulse, canAnimate {
        MemoraPulseIndicator(width: width)
      } else {
        MemoraSymbol(width: width, variant: .compact)
      }
    }
    .frame(width: width, height: MemoraBrandTokens.compactHeight(forWidth: width))
    .accessibilityHidden(true)
  }
}

private struct MemoraPulseIndicator: View {
  var width: CGFloat

  @State private var start = Date.now

  private static let period: Double = 1.8

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
      let elapsed = max(0, context.date.timeIntervalSince(start))
      let wave = MemoraThinkingMotion.ease(MemoraThinkingMotion.cycle(elapsed, period: Self.period))
      MemoraSymbol(width: width, variant: .compact)
        .opacity(1 - 0.45 * wave)
    }
    .onAppear { start = .now }
  }
}

private enum MemoraThinkingMotion {
  static func cycle(_ elapsed: TimeInterval, period: Double) -> Double {
    let value = elapsed.truncatingRemainder(dividingBy: period) / period
    return value < 0 ? value + 1 : value
  }

  static func ease(_ phase: Double) -> Double {
    0.5 - 0.5 * cos(2 * .pi * phase)
  }
}
