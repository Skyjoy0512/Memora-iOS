import SwiftUI

/// One approved drawing with the way it moves, read from `memora-live.json`,
/// `memora-live-states.json` and `memora-live-glyphs.json`.
/// Colours are roles, so one file serves light and dark. The numbers come from
/// the design canvas; do not round, retime or redraw them here.
struct MemoraLiveDrawing: Sendable {
  struct Part: Sendable {
    var path: Path
    var fill: Int
    var stroke: Int
    var lineWidth: CGFloat
  }

  enum Kind: String, Decodable, Sendable {
    /// Position, turn, size, slant and opacity.
    case move
    /// A window that opens from the left edge of the part.
    case reveal
    /// A mask that follows the stroke's own centre line.
    case trace
    /// The stroke itself, from one point of its length to another.
    case trim
  }

  struct Motion: Sendable {
    var kind: Kind
    var origin: CGPoint
    /// `[time, easing x1 y1 x2 y2, values...]`
    var steps: [[Double]]
    var guide: Path
    var guideLength: CGFloat
    var guideWidth: CGFloat
    /// Plays through once and stays, while the rest keeps going round.
    var isOnce: Bool
    var startsAfter: Double

    func values(at elapsed: Double, period: Double) -> [Double] {
      guard let first = steps.first, let last = steps.last else { return [] }
      let time: Double
      if isOnce {
        time = min(elapsed, last[0])
      } else if elapsed < startsAfter {
        time = 0
      } else {
        time = (elapsed - startsAfter).truncatingRemainder(dividingBy: period)
      }
      guard time > first[0] else { return Array(first[5...]) }
      guard let index = steps.firstIndex(where: { $0[0] > time }), index > 0 else { return Array(last[5...]) }
      let from = steps[index - 1], to = steps[index]
      let raw = (time - from[0]) / max(to[0] - from[0], 0.0001)
      let progress = Self.ease(raw, from[1], from[2], from[3], from[4])
      return zip(from[5...], to[5...]).map { $0 + ($1 - $0) * progress }
    }

    /// The same cubic curve the canvas uses; it may pass 1 and settle back.
    private static func ease(_ x: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
      if x1 == 0, y1 == 0, x2 == 1, y2 == 1 { return x }
      var low = 0.0, high = 1.0, t = x
      for _ in 0..<14 {
        t = (low + high) / 2
        let u = 1 - t
        let value = 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t
        if value < x { low = t } else { high = t }
      }
      let u = 1 - t
      return 3 * u * u * t * y1 + 3 * u * t * t * y2 + t * t * t
    }
  }

  struct Layer: Sendable {
    var parts: [Part]
    var motions: [Motion]
    var bounds: CGRect
  }

  var size: CGSize
  var period: Double
  var layers: [Layer]

  func draw(in context: GraphicsContext, size canvasSize: CGSize, elapsed: Double?,
            on tone: MemoraToneInk? = nil) {
    let scale = min(canvasSize.width / size.width, canvasSize.height / size.height)
    // Centre inside the canvas so a view with extra travel room around the
    // approved drawing keeps the drawing itself at the same scale.
    let origin = CGPoint(x: (canvasSize.width - size.width * scale) / 2,
                         y: (canvasSize.height - size.height * scale) / 2)
    for layer in layers {
      var ink = context
      ink.translateBy(x: origin.x, y: origin.y)
      ink.scaleBy(x: scale, y: scale)
      var trim: [Double]?
      if let elapsed {
        for motion in layer.motions {
          let v = motion.values(at: elapsed, period: period)
          switch motion.kind {
          case .move where v.count == 8:
            ink.translateBy(x: v[0] + motion.origin.x, y: v[1] + motion.origin.y)
            ink.rotate(by: .degrees(v[2]))
            ink.concatenate(CGAffineTransform(a: 1, b: tan(v[6] * .pi / 180), c: tan(v[5] * .pi / 180),
                                              d: 1, tx: 0, ty: 0))
            ink.scaleBy(x: max(abs(v[3]), 0.001) * (v[3] < 0 ? -1 : 1), y: max(abs(v[4]), 0.001) * (v[4] < 0 ? -1 : 1))
            ink.translateBy(x: -motion.origin.x, y: -motion.origin.y)
            ink.opacity *= min(1, max(0, v[7]))
          case .reveal where v.count == 2:
            let box = layer.bounds
            ink.clip(to: Path(CGRect(x: box.minX + box.width * v[0], y: box.minY - box.height * 0.1,
                                     width: max(0, box.width * (v[1] - v[0])), height: box.height * 1.2)))
          case .trace where v.count == 2:
            // Hide the last sliver by its drawn length, not a fixed fraction:
            // each drawing's guide has a different length, and even a few
            // points read as a stray dash above the illustration.
            let span = v[1] - v[0]
            let visibleLength = max(0, span) * motion.guideLength
            let fade = min(1, max(0, (visibleLength - 2) / 14))
            ink.opacity *= fade
            let line = fade > 0
              ? motion.guide.trimmedPath(from: v[0], to: v[1]) : Path()
            ink.clip(to: line.strokedPath(StrokeStyle(lineWidth: motion.guideWidth, lineCap: .butt, lineJoin: .round)))
          case .trim where v.count == 2:
            trim = v
          default:
            break
          }
        }
      }
      for part in layer.parts {
        if let color = Self.color(part.fill, on: tone) {
          ink.fill(part.path, with: .color(color), style: FillStyle(eoFill: true))
        }
        if let color = Self.color(part.stroke, on: tone) {
          let line = trim.map { $0[1] > $0[0] ? part.path.trimmedPath(from: $0[0], to: $0[1]) : Path() } ?? part.path
          ink.stroke(line, with: .color(color),
                     style: StrokeStyle(lineWidth: part.lineWidth, lineCap: .round, lineJoin: .round))
        }
      }
    }
  }

  /// On a dark tone the paper is the surface itself, so the drawing reads as
  /// light lines; on a light tone the paper stays white.
  private static func color(_ role: Int, on tone: MemoraToneInk?) -> Color? {
    let onDark = tone?.hasLightText == true
    return switch role {
    case 1: onDark ? tone?.text : MemoraPalette.textPrimary
    case 2: onDark ? tone?.surface : MemoraPalette.card
    case 3: onDark ? tone?.hairline : MemoraPalette.selection
    default: nil
    }
  }
}
