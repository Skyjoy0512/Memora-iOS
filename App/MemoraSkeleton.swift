import SwiftUI

/// Loading rows written by hand: each word is drawn in ink, then dries to gray.
/// One group per screen. Reduce Motion shows the finished gray writing.
struct MemoraSkeleton: View {
  var rowCount = 3

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.colorScheme) private var colorScheme
  @State private var start = Date.now

  var body: some View {
    let count = max(1, min(rowCount, 8))
    let height = CGFloat(count) * MemoraHandwriting.rowHeight
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || scenePhase != .active)) { context in
      Canvas { canvas, _ in
        let time = context.date.timeIntervalSince(start)
        for index in 0..<count {
          let row = MemoraHandwriting.rows[index % MemoraHandwriting.rows.count]
          let transform = CGAffineTransform(translationX: 0, y: CGFloat(index) * MemoraHandwriting.rowHeight)
          for word in row {
            draw(word, delay: Double(index) * MemoraHandwriting.stagger, time: time,
                 transform: transform, in: &canvas)
          }
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: height)
    .onAppear { start = .now }
    .accessibilityHidden(true)
  }

  private func draw(_ word: MemoraHandwriting.Word, delay: Double, time: Double,
                    transform: CGAffineTransform, in canvas: inout GraphicsContext) {
    let dry = colorScheme == .dark ? 0.36 : 0.80
    let wet = colorScheme == .dark ? 0.96 : 0.08
    var progress = 1.0
    var gray = dry
    var opacity = 1.0
    if !reduceMotion {
      var local = time - delay - word.start
      let cycle = MemoraHandwriting.cycle
      if local >= cycle { local = local.truncatingRemainder(dividingBy: cycle) }
      guard local > 0 else { return }
      progress = 1 - pow(1 - min(1, local / word.duration), 1.4)
      let age = smooth((local - word.duration * 0.6) / 1.1)
      gray = wet + (dry - wet) * age
      opacity = 1 - min(1, max(0, (local - (cycle - 0.55)) / 0.45))
    }
    let path = word.path.trimmedPath(from: 0, to: progress).applying(transform)
    canvas.stroke(path, with: .color(Color(white: gray, opacity: opacity)),
                  style: StrokeStyle(lineWidth: word.lineWidth, lineCap: .round, lineJoin: .round))
  }

  private func smooth(_ value: Double) -> Double {
    let x = min(1, max(0, value))
    return x * x * (3 - 2 * x)
  }
}
