#if DEBUG
import SwiftUI

/// DEBUG-only study of the monochrome mark's three parts. Production keeps the
/// exact static symbol; these scenes only compare the meaning of the motion.
struct MemoraBrandMonochromeMotion: View {
  enum Scene: String, CaseIterable, Identifiable {
    case origin
    case accumulation
    case retrieval
    case synthesis

    var id: Self { self }
    var title: String {
      switch self {
      case .origin: "Origin"
      case .accumulation: "Accumulation"
      case .retrieval: "Retrieval"
      case .synthesis: "Synthesis"
      }
    }
    var detail: String {
      switch self {
      case .origin: "円から始まり、二本の矩形が静かに加わる。"
      case .accumulation: "保存の確定に合わせて、上段から下段へ積み上がる。"
      case .retrieval: "形状を変えず、線の濃淡だけで検索中を示す。"
      case .synthesis: "取得した根拠から、二本の矩形が揃っていく。"
      }
    }
    var duration: Double {
      switch self {
      case .origin: 0.78
      case .accumulation: 0.62
      case .retrieval: 1.4
      case .synthesis: 0.96
      }
    }
  }

  var scene: Scene
  var width: CGFloat = 160
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var startedAt = Date.now

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { context in
      let elapsed = max(0, context.date.timeIntervalSince(startedAt))
      let progress = reduceMotion ? 1 : min(1, elapsed / scene.duration)
      Canvas { graphics, size in
        draw(progress: progress, in: &graphics, size: size)
      }
    }
    .frame(width: width, height: MemoraBrandTokens.height(forWidth: width))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Memora、\(scene.title)のモーション")
    .onAppear { startedAt = .now }
  }

  private func draw(progress: Double, in context: inout GraphicsContext, size: CGSize) {
    let scale = min(size.width / MemoraBrandTokens.symbolWidth,
      size.height / MemoraBrandTokens.symbolHeight)
    let origin = CGPoint(x: (size.width - MemoraBrandTokens.symbolWidth * scale) / 2,
      y: (size.height - MemoraBrandTokens.symbolHeight * scale) / 2)
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
      CGRect(x: origin.x + x * scale, y: origin.y + y * scale,
        width: w * scale, height: h * scale)
    }

    let eased = minimumJerk(progress)
    let circle = Path(ellipseIn: rect(0, 0, 160, 160))
    let upper = Path(rect(183, 0, 210 * barProgress(0, eased), 68))
    let lower = Path(rect(183, 92, 245 * barProgress(1, eased), 68))
    let ink = Color.primary

    switch scene {
    case .origin:
      context.fill(circle, with: .color(ink.opacity(0.25 + 0.75 * eased)))
      context.fill(upper, with: .color(ink))
      context.fill(lower, with: .color(ink))
    case .accumulation:
      context.fill(circle, with: .color(ink))
      context.fill(upper, with: .color(ink))
      context.fill(lower, with: .color(ink))
    case .retrieval:
      let pulse = 0.55 + 0.45 * (0.5 - 0.5 * cos(2 * .pi * eased))
      context.fill(circle, with: .color(ink.opacity(pulse)))
      context.fill(upper, with: .color(ink.opacity(pulse)))
      context.fill(lower, with: .color(ink.opacity(pulse)))
    case .synthesis:
      context.fill(circle, with: .color(ink))
      context.fill(upper, with: .color(ink))
      context.fill(lower, with: .color(ink))
    }
  }

  private func barProgress(_ index: Int, _ progress: Double) -> CGFloat {
    let start = scene == .accumulation ? Double(index) * 0.28 : 0
    let local = min(1, max(0, (progress - start) / (1 - start)))
    return CGFloat(minimumJerk(local))
  }

  private func minimumJerk(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * x * (10 + x * (-15 + 6 * x))
  }
}
#endif
