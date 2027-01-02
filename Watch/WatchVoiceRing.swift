import SwiftUI

/// Geometry of the one-stroke voice ring, kept in the mockup's 416 × 496 space
/// and scaled to the watch's actual width.
enum WatchRingGeometry {
  static let canvasWidth: CGFloat = 416
  static let centerX: CGFloat = 208
  static let centerY: CGFloat = 252
  static let radius: CGFloat = 170

  static func ease(_ value: Double) -> Double {
    let x = min(1, max(0, value))
    return x * x * (3 - 2 * x)
  }

  static func point(p: Double, turn: Double, loops: Double, radius R: Double, centerY cy: Double, level: Double) -> CGPoint {
    let levelBase = 0.42 + 0.78 * min(1, max(0, level))
    let ripple = 0.94 + 0.2 * sin(p * 23) * sin(p * 9 + 1)
    let voice = levelBase * ripple
    let size = ease(p / 0.07) * voice * loops * R / 170
    let phase = 2 * .pi * p * 7.3333
    let base = -.pi / 2 + 2 * .pi * (p + turn)
    let r = R - 24 * size * (1 - cos(phase))
    let along = 34 * size * sin(phase)
    return CGPoint(
      x: centerX + r * cos(base) - along * sin(base),
      y: cy + r * sin(base) + along * cos(base)
    )
  }

  static func strokeStyle(width: CGFloat = 7) -> StrokeStyle {
    StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round)
  }
}

/// The live recording ring: a pen draws clockwise from the top, old ink fades
/// within 0.7 of a lap, and the loop size follows the microphone level.
struct WatchRecordingRing: View {
  var baseElapsed: TimeInterval
  var level: Double

  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var anchorDate = Date()
  @State private var anchorElapsed: TimeInterval = 0

  private let lap: Double = 12

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
      Canvas { canvas, size in
        let scale = size.width / WatchRingGeometry.canvasWidth
        canvas.scaleBy(x: scale, y: scale)
        if reduceMotion {
          drawFullRing(into: &canvas, color: WatchPalette.textPrimary, level: level, width: 7)
        } else {
          let head = max(0, anchorElapsed + context.date.timeIntervalSince(anchorDate)) / lap
          drawRecording(into: &canvas, head: head)
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear {
      anchorDate = Date()
      anchorElapsed = baseElapsed
    }
  }

  private func drawRecording(into canvas: inout GraphicsContext, head: Double) {
    let piece = 1.0 / 36.0
    let full = 0.35
    let gone = 0.7
    let start = max(0, Int(floor((head - gone) / piece)))
    let end = Int(ceil(head / piece))
    guard end >= start else { return }
    for n in start..<end {
      let from = Double(n) * piece
      let to = min(head, from + piece)
      guard to > from else { continue }
      var path = Path()
      for i in 0...10 {
        let p = from + (to - from) * Double(i) / 10
        let point = WatchRingGeometry.point(
          p: p, turn: 0, loops: 1,
          radius: Double(WatchRingGeometry.radius), centerY: Double(WatchRingGeometry.centerY),
          level: level
        )
        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      let v = min(1, max(0, (gone - (head - from)) / (gone - full)))
      canvas.stroke(path, with: .color(WatchPalette.textPrimary.opacity(v)),
                    style: WatchRingGeometry.strokeStyle())
    }
  }

  private func drawFullRing(into canvas: inout GraphicsContext, color: Color, level: Double, width: CGFloat) {
    var path = Path()
    let steps = 180
    for i in 0...steps {
      let p = Double(i) / Double(steps)
      let point = WatchRingGeometry.point(
        p: p, turn: 0, loops: 1,
        radius: Double(WatchRingGeometry.radius), centerY: Double(WatchRingGeometry.centerY),
        level: level
      )
      if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    canvas.stroke(path, with: .color(color), style: WatchRingGeometry.strokeStyle(width: width))
  }
}

/// A still ring used on the wrist-down screen and for Reduce Motion.
struct WatchStaticRing: View {
  var color: Color = WatchPalette.ringDim
  var level: Double = 0.58
  var width: CGFloat = 7

  var body: some View {
    Canvas { canvas, size in
      let scale = size.width / WatchRingGeometry.canvasWidth
      canvas.scaleBy(x: scale, y: scale)
      var path = Path()
      let steps = 220
      for i in 0...steps {
        let p = Double(i) / Double(steps)
        let point = WatchRingGeometry.point(
          p: p, turn: 0, loops: 1,
          radius: Double(WatchRingGeometry.radius), centerY: Double(WatchRingGeometry.centerY),
          level: level
        )
        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
      }
      canvas.stroke(path, with: .color(color), style: WatchRingGeometry.strokeStyle(width: width))
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}

/// The save animation: the pen spins faster, the loops loosen, the ring shrinks
/// into the green circle and the check is drawn after the save succeeded.
struct WatchSavingRing: View {
  var start: Date
  var saved: Bool

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { context in
      Canvas { canvas, size in
        let scale = size.width / WatchRingGeometry.canvasWidth
        canvas.scaleBy(x: scale, y: scale)
        if reduceMotion {
          drawFinal(into: &canvas, showCheck: true)
        } else {
          let t = max(0, context.date.timeIntervalSince(start))
          drawSaving(into: &canvas, t: t)
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  private func drawSaving(into canvas: inout GraphicsContext, t: Double) {
    let spin = 1.8
    let rawK = t / spin
    let k = saved ? min(1, rawK) : min(0.45, rawK)
    let turn = 3 * pow(k, 2.6)
    let loops = 1 - WatchRingGeometry.ease((k - 0.25) / 0.5)
    let shrink = WatchRingGeometry.ease((k - 0.4) / 0.6)
    let close = WatchRingGeometry.ease((k - 0.75) / 0.25)
    let green = WatchRingGeometry.ease((k - 0.5) / 0.5)
    let R = 170 + (78 - 170) * shrink
    let cy = 252 + (150 - 252) * shrink
    let full = 0.35 + 0.67 * close
    let gone = 0.7 + 0.35 * close
    let head = 2.58 + t / 12.0
    let piece = 1.0 / 36.0
    let startN = max(0, Int(floor((head - min(1, gone)) / piece)))
    let endN = Int(ceil(head / piece))
    let color = mixColor(green)
    if endN >= startN {
      for n in startN..<endN {
        let from = Double(n) * piece
        let to = min(head, from + piece)
        guard to > from else { continue }
        var path = Path()
        for i in 0...10 {
          let p = from + (to - from) * Double(i) / 10
          let point = WatchRingGeometry.point(p: p, turn: turn, loops: loops, radius: R, centerY: cy, level: 1)
          if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        let v = min(1, max(0, (gone - (head - from)) / (gone - full)))
        canvas.stroke(path, with: .color(color.opacity(v)),
                      style: WatchRingGeometry.strokeStyle())
      }
    }
    let tick = WatchRingGeometry.ease((t - spin) / 0.3)
    if tick > 0 {
      let a = min(1, tick / 0.36)
      let b = max(0, (tick - 0.36) / 0.64)
      var check = Path()
      check.move(to: CGPoint(x: 172, y: 152))
      check.addLine(to: CGPoint(x: 172 + 25 * a, y: 152 + 26 * a))
      if b > 0 {
        check.addLine(to: CGPoint(x: 197 + 48 * b, y: 178 - 54 * b))
      }
      canvas.stroke(check, with: .color(color),
                    style: WatchRingGeometry.strokeStyle(width: 8))
    }
  }

  private func drawFinal(into canvas: inout GraphicsContext, showCheck: Bool) {
    let circle = Path(ellipseIn: CGRect(x: 208 - 78, y: 150 - 78, width: 156, height: 156))
    canvas.stroke(circle, with: .color(WatchPalette.success),
                  style: WatchRingGeometry.strokeStyle())
    guard showCheck else { return }
    var check = Path()
    check.move(to: CGPoint(x: 172, y: 152))
    check.addLine(to: CGPoint(x: 197, y: 178))
    check.addLine(to: CGPoint(x: 245, y: 124))
    canvas.stroke(check, with: .color(WatchPalette.success),
                  style: WatchRingGeometry.strokeStyle(width: 8))
  }

  private func mixColor(_ green: Double) -> Color {
    let r = (245 + (155 - 245) * green) / 255
    let g = (245 + (199 - 245) * green) / 255
    let b = (245 + (154 - 245) * green) / 255
    return Color(red: r, green: g, blue: b)
  }
}

/// The finished green circle and check used on the saved screen.
struct WatchSavedMark: View {
  var body: some View {
    Canvas { canvas, size in
      let scale = size.width / WatchRingGeometry.canvasWidth
      canvas.scaleBy(x: scale, y: scale)
      let circle = Path(ellipseIn: CGRect(x: 208 - 78, y: 150 - 78, width: 156, height: 156))
      canvas.stroke(circle, with: .color(WatchPalette.success),
                    style: WatchRingGeometry.strokeStyle())
      var check = Path()
      check.move(to: CGPoint(x: 172, y: 152))
      check.addLine(to: CGPoint(x: 197, y: 178))
      check.addLine(to: CGPoint(x: 245, y: 124))
      canvas.stroke(check, with: .color(WatchPalette.success),
                    style: WatchRingGeometry.strokeStyle(width: 8))
    }
    .accessibilityHidden(true)
  }
}
