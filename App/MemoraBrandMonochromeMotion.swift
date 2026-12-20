#if DEBUG
import SwiftUI

/// DEBUG-only study of the monochrome mark's seven parts. Production keeps the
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
      case .origin: "円から始まり、三組の矩形が静かに加わる。"
      case .accumulation: "保存の確定に合わせて、左の組から順に揃う。"
      case .retrieval: "形状を変えず、線の濃淡だけで検索中を示す。"
      case .synthesis: "取得した根拠から、矩形の組が順に揃っていく。"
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
    let circle = Path(ellipseIn: rect(432, 0, 120, 120))
    let pairs: [[CGRect]] = [
      [rect(0, 0, 50, 120), rect(70, 0, 50, 120)],
      [rect(144, 0, 120, 50), rect(144, 70, 120, 50)],
      [rect(288, 0, 50, 120), rect(358, 0, 50, 120)],
    ]
    let ink = Color.primary

    switch scene {
    case .origin:
      context.fill(circle, with: .color(ink.opacity(0.25 + 0.75 * eased)))
      for (index, pair) in pairs.enumerated() {
        let opacity = barProgress(index, eased)
        for piece in pair {
          context.fill(Path(piece), with: .color(ink.opacity(opacity)))
        }
      }
    case .accumulation:
      context.fill(circle, with: .color(ink))
      for (index, pair) in pairs.enumerated() {
        let opacity = barProgress(index, eased)
        for piece in pair {
          context.fill(Path(piece), with: .color(ink.opacity(opacity)))
        }
      }
    case .retrieval:
      let pulse = 0.55 + 0.45 * (0.5 - 0.5 * cos(2 * .pi * eased))
      context.fill(circle, with: .color(ink.opacity(pulse)))
      for pair in pairs {
        for piece in pair {
          context.fill(Path(piece), with: .color(ink.opacity(pulse)))
        }
      }
    case .synthesis:
      context.fill(circle, with: .color(ink))
      for (index, pair) in pairs.enumerated() {
        let opacity = barProgress(index, eased)
        for piece in pair {
          context.fill(Path(piece), with: .color(ink.opacity(opacity)))
        }
      }
    }
  }

  private func barProgress(_ index: Int, _ progress: Double) -> Double {
    let start = (scene == .accumulation || scene == .synthesis) ? Double(index) * 0.24 : 0
    let local = min(1, max(0, (progress - start) / (1 - start)))
    return minimumJerk(local)
  }

  private func minimumJerk(_ t: Double) -> Double {
    let x = min(1, max(0, t))
    return x * x * x * (10 + x * (-15 + 6 * x))
  }
}
#endif
