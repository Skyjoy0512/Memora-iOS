import SwiftUI

/// Recording: the voice as the mark's own loops, as large as the sound.
/// Paused: the line lies still in gray. Pass the newest level last.
struct MemoraVoiceLine: View {
  /// 0...1, oldest first. An empty array draws the resting line.
  var levels: [Double]
  var isPaused = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraInk) private var ink
  @Environment(\.scenePhase) private var scenePhase
  @State private var heightScale: CGFloat = 1

  var body: some View {
    ZStack {
      TimelineView(.animation(minimumInterval: 1 / 30, paused: isPaused || reduceMotion || scenePhase != .active)) { context in
        Canvas { canvas, size in
          let time = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3_600)
          canvas.stroke(line(in: size, time: time),
                        with: .color(isPaused ? ink?.sub ?? MemoraPalette.textSecondary : ink?.text ?? MemoraPalette.textPrimary),
                        style: StrokeStyle(lineWidth: max(2, size.width * 0.0145), lineCap: .round, lineJoin: .round))
        }
      }
      .scaleEffect(x: isPaused ? 0.04 : 1, y: heightScale, anchor: .center)
      .opacity(isPaused && !reduceMotion ? 0 : 1)

      Circle()
        .fill(ink?.sub ?? MemoraPalette.textSecondary)
        .frame(width: 7, height: 7)
        .scaleEffect(isPaused ? 1 : 0.01)
        .opacity(isPaused ? 1 : 0)
        .animation(reduceMotion ? nil : .interpolatingSpring(stiffness: 70, damping: 13), value: isPaused)
    }
    .onAppear {
      heightScale = isPaused ? 0.03 : 1
    }
    .onChange(of: isPaused) { _, paused in
      guard !reduceMotion else {
        heightScale = paused ? 0.03 : 1
        return
      }
      withAnimation(.interpolatingSpring(stiffness: 70, damping: 13)) {
        heightScale = paused ? 0.03 : 1
      }
    }
    .onChange(of: reduceMotion) { _, reduced in
      if reduced { heightScale = isPaused ? 0.03 : 1 }
    }
    .accessibilityHidden(true)
  }

  private func level(at u: Double) -> Double {
    guard !isPaused, !levels.isEmpty else { return 0 }
    let position = u * Double(levels.count - 1)
    let lower = Int(position)
    let upper = min(levels.count - 1, lower + 1)
    let mixed = levels[lower] + (levels[upper] - levels[lower]) * (position - Double(lower))
    return pow(min(1, max(0, mixed)), 0.6)
  }

  private func line(in size: CGSize, time: Double) -> Path {
    let unit = Double(size.width) / 320
    let base = Double(size.height) / 2 + 7 * unit
    var path = Path()
    let steps = 440
    for index in 0...steps {
      let u = Double(index) / Double(steps)
      let angle = 2 * Double.pi * (u * 9 - time * 1.25)
      let loop = smooth(u / 0.12) * smooth((1 - u) / 0.12) * level(at: u)
      let lift = 1 - cos(angle)
      let x = (10 + 300 * u + 15 * loop * sin(angle) + 3 * loop * lift) * unit
      let y = base + (-19 * loop * lift + 9 * loop + 1.3 * sin(u * 9)) * unit
      let point = CGPoint(x: x, y: y)
      if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
  }

  private func smooth(_ value: Double) -> Double {
    let x = min(1, max(0, value))
    return x * x * (3 - 2 * x)
  }
}
