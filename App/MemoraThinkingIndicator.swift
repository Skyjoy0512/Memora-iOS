import SwiftUI

/// The Ask AI thinking mark. A motion candidate is shown only where it is
/// compared; production keeps the approved static symbol until one is chosen.
struct MemoraThinkingIndicator: View {
  enum Motion: String, CaseIterable, Identifiable {
    case still
    case formation
    case resonance
    case continuity
    case pulse

    var id: Self { self }

    static var animatedCases: [Self] {
      allCases.filter { $0 != .still }
    }

    var title: String {
      switch self {
      case .still: "静止（現行）"
      case .formation: "A — Formation"
      case .resonance: "B — Resonance"
      case .continuity: "C — Continuity"
      case .pulse: "D — Subtle Pulse"
      }
    }

    var detail: String {
      switch self {
      case .still: "承認前の現行表示。形を変えず、既存の状態行だけが動きます。"
      case .formation: "開いた円弧が、同じ半径のまま閉じた円へ形成されます。"
      case .resonance: "円弧と円が時間差で応答し、知識どうしの関係を示します。"
      case .continuity: "同じ曲率を保ったまま線が伸縮し、形が継承されます。"
      case .pulse: "形状はそのままに、線の濃淡だけが静かに変わります。"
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

  private var height: CGFloat {
    MemoraBrandTokens.height(forWidth: width)
  }

  var body: some View {
    Group {
      if motion == .still || !canAnimate {
        MemoraSymbol(width: width)
      } else if motion == .pulse {
        MemoraPulseIndicator(width: width)
      } else {
        MemoraMotionIndicator(motion: motion, width: width)
      }
    }
    .frame(width: width, height: height)
    .accessibilityHidden(true)
  }
}

/// Candidate A, B and C share the supplied geometry: one radius, one 7pt
/// stroke, butt caps, and a fixed 147×71 frame.
private struct MemoraMotionIndicator: View {
  var motion: MemoraThinkingIndicator.Motion
  var width: CGFloat

  @State private var start = Date.now

  private var scale: CGFloat { width / MemoraBrandTokens.symbolWidth }
  private var height: CGFloat { MemoraBrandTokens.height(forWidth: width) }

  private var period: Double {
    switch motion {
    case .formation: 2.6
    case .resonance: 2.2
    case .continuity: 2.4
    case .still, .pulse: 2.4
    }
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
      let elapsed = max(0, context.date.timeIntervalSince(start))
      let phase = MemoraThinkingMotion.cycle(elapsed, period: period)
      ZStack(alignment: .topLeading) {
        arch(phase: phase)
        ring(phase: phase)
      }
      .frame(width: width, height: height)
    }
    .onAppear { start = .now }
  }

  @ViewBuilder
  private func arch(phase: Double) -> some View {
    switch motion {
    case .resonance:
      let wave = MemoraThinkingMotion.ease(phase)
      MemoraBrandArcShape(legLength: MemoraBrandTokens.verticalLength)
        .stroke(stroke, style: strokeStyle)
        .scaleEffect(CGFloat(1 - 0.04 * wave), anchor: Self.archAnchor)
        .opacity(1 - 0.45 * wave)
    case .continuity:
      let wave = MemoraThinkingMotion.ease(phase)
      MemoraBrandArcShape(legLength: CGFloat(20 + 12 * wave))
        .stroke(stroke, style: strokeStyle)
    default:
      MemoraBrandArcShape(legLength: MemoraBrandTokens.verticalLength)
        .stroke(stroke, style: strokeStyle)
    }
  }

  @ViewBuilder
  private func ring(phase: Double) -> some View {
    switch motion {
    case .formation:
      MemoraBrandRingShape(progress: CGFloat(0.5 + 0.5 * MemoraThinkingMotion.ease(phase)))
        .stroke(stroke, style: strokeStyle)
    case .resonance:
      let wave = MemoraThinkingMotion.ease(phase - 0.18)
      MemoraBrandRingShape(progress: 1)
        .stroke(stroke, style: strokeStyle)
        .scaleEffect(CGFloat(1 - 0.04 * wave), anchor: Self.ringAnchor)
        .opacity(1 - 0.45 * wave)
    case .continuity:
      let wave = MemoraThinkingMotion.ease(phase)
      MemoraBrandRingShape(progress: CGFloat(0.82 + 0.18 * wave))
        .stroke(stroke, style: strokeStyle)
    default:
      MemoraBrandRingShape(progress: 1)
        .stroke(stroke, style: strokeStyle)
    }
  }

  private var stroke: Color {
    MemoraBrandColor.primary
  }

  private var strokeStyle: StrokeStyle {
    StrokeStyle(lineWidth: MemoraBrandTokens.strokeWidth * scale,
      lineCap: .butt, lineJoin: .miter)
  }

  private static let archAnchor = UnitPoint(
    x: 35.5 / MemoraBrandTokens.symbolWidth,
    y: 35.5 / MemoraBrandTokens.symbolHeight)

  private static let ringAnchor = UnitPoint(
    x: 111.5 / MemoraBrandTokens.symbolWidth,
    y: 35.5 / MemoraBrandTokens.symbolHeight)
}

/// Candidate D keeps the supplied artwork untouched and only changes its ink.
private struct MemoraPulseIndicator: View {
  var width: CGFloat

  @State private var start = Date.now

  private static let period: Double = 1.8

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30)) { context in
      let elapsed = max(0, context.date.timeIntervalSince(start))
      let wave = MemoraThinkingMotion.ease(MemoraThinkingMotion.cycle(elapsed, period: Self.period))
      MemoraSymbol(width: width)
        .opacity(1 - 0.55 * wave)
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

/// The open arc with its two vertical legs. The legs grow downward from the
/// fixed arc ends, so the shared radius never changes.
private struct MemoraBrandArcShape: Shape {
  var legLength: CGFloat = MemoraBrandTokens.verticalLength

  var animatableData: CGFloat {
    get { legLength }
    set { legLength = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let scale = rect.width / MemoraBrandTokens.symbolWidth
    let center = CGPoint(x: 35.5 * scale, y: 35.5 * scale)
    let radius = MemoraBrandTokens.radius * scale
    let arcY = 35.5 * scale

    var path = Path()
    path.move(to: CGPoint(x: 3.5 * scale, y: arcY + legLength * scale))
    path.addLine(to: CGPoint(x: 3.5 * scale, y: arcY))
    MemoraBrandPath.appendArc(to: &path, center: center, radius: radius,
      start: .pi, end: 2 * .pi)
    path.addLine(to: CGPoint(x: 67.5 * scale, y: arcY + legLength * scale))
    return path
  }
}

/// The closed circle. An unfinished progress leaves the gap at the bottom,
/// where the open arc's remembered form can close.
private struct MemoraBrandRingShape: Shape {
  var progress: CGFloat = 1

  var animatableData: CGFloat {
    get { progress }
    set { progress = newValue }
  }

  func path(in rect: CGRect) -> Path {
    let scale = rect.width / MemoraBrandTokens.symbolWidth
    let center = CGPoint(x: 111.5 * scale, y: 35.5 * scale)
    let radius = MemoraBrandTokens.radius * scale
    let start = CGFloat.pi / 2
    let end = start + 2 * .pi * max(0, min(progress, 1))

    var path = Path()
    MemoraBrandPath.appendArc(to: &path, center: center, radius: radius,
      start: start, end: end)
    return path
  }
}

private enum MemoraBrandPath {
  /// A sampled arc rather than `addArc`, so the start and direction do not
  /// depend on the platform's flipped-angle convention.
  static func appendArc(to path: inout Path, center: CGPoint, radius: CGFloat,
    start: CGFloat, end: CGFloat) {
    let segments = max(2, Int(abs(end - start) * 64))
    for step in 0...segments {
      let angle = start + (end - start) * CGFloat(step) / CGFloat(segments)
      let point = CGPoint(x: center.x + radius * cos(angle),
        y: center.y + radius * sin(angle))
      if path.isEmpty {
        path.move(to: point)
      } else {
        path.addLine(to: point)
      }
    }
  }
}
