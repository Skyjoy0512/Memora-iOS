import SwiftUI

private func partialPath(_ points: [CGPoint], fraction: Double) -> Path {
  var path = Path()
  guard fraction > 0, points.count > 1 else { return path }
  let clamped = min(1, fraction)
  let last = Double(points.count - 1) * clamped
  let whole = Int(floor(last))
  let rest = last - Double(whole)
  let shown = Array(points[0...whole])
  if whole == 0 {
    path.move(to: points[0])
    if rest > 0, points.count > 1 {
      let a = points[0], b = points[1]
      path.addLine(to: CGPoint(x: a.x + (b.x - a.x) * rest, y: a.y + (b.y - a.y) * rest))
    }
    return path
  }
  path.move(to: shown[0])
  for point in shown.dropFirst() { path.addLine(to: point) }
  if rest > 0, whole + 1 < points.count {
    let a = points[whole], b = points[whole + 1]
    path.addLine(to: CGPoint(x: a.x + (b.x - a.x) * rest, y: a.y + (b.y - a.y) * rest))
  }
  return path
}

private func arcPoints(cx: Double, cy: Double, r: Double, from: Double, to: Double) -> [CGPoint] {
  (0...30).map { index in
    let angle = (from + (to - from) * Double(index) / 30) * .pi / 180
    return CGPoint(x: cx + r * cos(angle), y: cy + r * sin(angle))
  }
}

private func ease(_ value: Double) -> Double {
  let x = min(1, max(0, value))
  return x * x * (3 - 2 * x)
}

/// The illustration shown when a call or Siri stops the recording: the line
/// is drawn from the left, then two pause bars drop and bounce into place.
struct WatchInterruptedIllustration: View {
  var scale: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date()
  @State private var finished = false

  private let duration: Double = 2.0

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: finished || reduceMotion)) { context in
      Canvas { canvas, size in
        let s = size.width / 240
        canvas.scaleBy(x: s, y: s)
        let t = reduceMotion ? 4 : min(max(0, context.date.timeIntervalSince(start)), duration)
        let points: [CGPoint] = (0...200).map { index in
          let u = Double(index) / 200
          let phase = 1.19 + (7 * .pi - 1.19) * u
          return CGPoint(x: 20 + 138 * u - 17 * sin(phase), y: 84 - 27 * (1 - cos(phase)))
        }
        let line = partialPath(points, fraction: t / 1.4)
        canvas.stroke(line, with: .color(WatchPalette.textPrimary),
                      style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))

        for (from, xPos) in [(1.5, 190.0), (1.62, 216.0)] {
          let x = (t - from) / 0.45
          guard x > 0 else { continue }
          let y = x >= 1 ? 0 : -46 * exp(-4 * x) * cos(7 * x)
          let opacity = min(1, x * 4)
          var bar = Path()
          bar.move(to: CGPoint(x: xPos, y: 32 + y))
          bar.addLine(to: CGPoint(x: xPos, y: 84 + y))
          canvas.stroke(bar, with: .color(WatchPalette.textPrimary.opacity(opacity)),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
        }
      }
    }
    .frame(width: 120 * scale, height: 55 * scale)
    .task {
      guard !reduceMotion else { return }
      try? await Task.sleep(for: .seconds(duration))
      finished = true
    }
    .accessibilityHidden(true)
  }
}

/// The microphone illustration with a diagonal slash that shakes once.
struct WatchMicIllustration: View {
  var scale: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date()
  @State private var finished = false

  private let duration: Double = 2.4

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: finished || reduceMotion)) { context in
      Canvas { canvas, size in
        let s = size.width / 240
        canvas.scaleBy(x: s, y: s)
        let t = reduceMotion ? 4 : min(max(0, context.date.timeIntervalSince(start)), duration)
        let body = arcPoints(cx: 120, cy: 40, r: 20, from: 180, to: 360)
          + arcPoints(cx: 120, cy: 74, r: 20, from: 0, to: 180)
          + [CGPoint(x: 100, y: 40)]
        let stand = arcPoints(cx: 120, cy: 74, r: 37, from: 180, to: 90)
          + arcPoints(cx: 120, cy: 74, r: 37, from: 90, to: 0)
        let foot = [CGPoint(x: 120, y: 111), CGPoint(x: 120, y: 130)]
        let slash = [CGPoint(x: 66, y: 20), CGPoint(x: 174, y: 128)]
        let shakeX = t - 1.75
        let shake = (shakeX > 0 && shakeX < 0.6) ? 7 * sin(shakeX * 31) * (1 - shakeX / 0.6) : 0
        let style = StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)

        func shifted(_ path: Path) -> Path {
          path.applying(CGAffineTransform(translationX: shake, y: 0))
        }

        let bodyPath = partialPath(body, fraction: ease(t / 0.7))
        let standPath = partialPath(stand, fraction: ease((t - 0.6) / 0.45))
        let footPath = partialPath(foot, fraction: (t - 1) / 0.2)
        let slashPath = partialPath(slash, fraction: ease((t - 1.45) / 0.3))

        canvas.stroke(shifted(bodyPath), with: .color(WatchPalette.textPrimary), style: style)
        canvas.stroke(shifted(standPath), with: .color(WatchPalette.textPrimary), style: style)
        canvas.stroke(shifted(footPath), with: .color(WatchPalette.textPrimary), style: style)
        canvas.stroke(shifted(slashPath), with: .color(WatchPalette.background),
                      style: StrokeStyle(lineWidth: 23, lineCap: .round, lineJoin: .round))
        canvas.stroke(shifted(slashPath), with: .color(WatchPalette.textPrimary), style: style)
      }
    }
    .frame(width: 120 * scale, height: 70 * scale)
    .task {
      guard !reduceMotion else { return }
      try? await Task.sleep(for: .seconds(duration))
      finished = true
    }
    .accessibilityHidden(true)
  }
}

/// The low-battery illustration: the outline is drawn, then the fill falls to
/// the target level (18% before recording, 5% when recording is stopped).
struct WatchBatteryIllustration: View {
  var targetLevel: Double
  var scale: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date()
  @State private var finished = false

  private let duration: Double = 2.4

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: finished || reduceMotion)) { context in
      Canvas { canvas, size in
        let s = size.width / 240
        canvas.scaleBy(x: s, y: s)
        let t = reduceMotion ? 4 : min(max(0, context.date.timeIntervalSince(start)), duration)
        let corner: (Double, Double, Double) -> [CGPoint] = { cx, cy, from in
          (0...10).map { index in
            let angle = (from + 9 * Double(index)) * .pi / 180
            return CGPoint(x: cx + 16 * cos(angle), y: cy + 16 * sin(angle))
          }
        }
        let shell = corner(68, 36, 180) + corner(160, 36, 270) + corner(160, 76, 0)
          + corner(68, 76, 90) + [CGPoint(x: 52, y: 36)]
        let tip = [CGPoint(x: 193, y: 46), CGPoint(x: 193, y: 66)]
        let style = StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round)
        canvas.stroke(partialPath(shell, fraction: ease(t / 0.8)), with: .color(WatchPalette.textPrimary), style: style)
        canvas.stroke(partialPath(tip, fraction: (t - 0.8) / 0.15), with: .color(WatchPalette.textPrimary), style: style)

        let left = 1 - (1 - targetLevel) * ease((t - 1.1) / 1)
        let width = 88 * left
        let fillOpacity = ease((t - 0.8) / 0.25)
        if width > 0.5 {
          let rect = Path(roundedRect: CGRect(x: 70, y: 38, width: width, height: 36), cornerRadius: 5)
          canvas.fill(rect, with: .color(WatchPalette.textPrimary.opacity(fillOpacity)))
        }
      }
    }
    .frame(width: 120 * scale, height: 55 * scale)
    .task {
      guard !reduceMotion else { return }
      try? await Task.sleep(for: .seconds(duration))
      finished = true
    }
    .accessibilityHidden(true)
  }
}

/// The continuously moving line on the "still recording" screen, with the
/// left edge fading into the black background.
struct WatchLongRecordingIllustration: View {
  var scale: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var start = Date()

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
      Canvas { canvas, size in
        let s = size.width / 240
        canvas.scaleBy(x: s, y: s)
        let t = reduceMotion ? 2 : max(0, context.date.timeIntervalSince(start))
        let head = t * 3.6
        var path = Path()
        for index in 0...260 {
          let back = 32 * (1 - Double(index) / 260)
          let phase = head - back
          let point = CGPoint(x: 200 - 6.3 * back - 17 * sin(phase),
                              y: 84 - 27 * (1 - cos(phase)))
          if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        canvas.stroke(path, with: .color(WatchPalette.textPrimary),
                      style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
      }
    }
    .frame(width: 120 * scale, height: 55 * scale)
    .mask(
      LinearGradient(
        stops: [
          .init(color: .clear, location: 0),
          .init(color: .black, location: 0.45),
          .init(color: .black, location: 1),
        ],
        startPoint: .leading,
        endPoint: .trailing
      )
    )
    .accessibilityHidden(true)
  }
}
