import SwiftUI

/// Reads the drawings once and keeps the parsed paths, so a list of empty
/// states or the tab bar never parses the same numbers twice.
extension MemoraLiveDrawing {
  private struct File: Decodable, Sendable {
    struct Part: Decodable, Sendable {
      var f: Int
      var s: Int
      var w: CGFloat
      var d: String
    }

    struct Motion: Decodable, Sendable {
      var k: Kind
      var o: [CGFloat]?
      var s: [[Double]]
      var d: String?
      var w: CGFloat?
      var once: Bool?
      var after: Double?
    }

    struct Layer: Decodable, Sendable {
      var p: [Part]
      var m: [Motion]
    }

    var w: CGFloat
    var h: CGFloat
    var t: Double
    var u: CGFloat
    var l: [Layer]
  }

  private static let files: [String: File] = {
    var all: [String: File] = [:]
    // The second file holds the drawings that say exactly what is missing, the
    // third the folder symbols and the icons that turn into another icon.
    for name in ["memora-live", "memora-live-states", "memora-live-glyphs", "memora-live-moments"] {
      guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let drawings = try? JSONDecoder().decode([String: File].self, from: data) else { continue }
      all.merge(drawings) { first, _ in first }
    }
    return all
  }()

  @MainActor private static var cache: [String: MemoraLiveDrawing] = [:]

  /// Parses the bundled drawings off the main actor, so the first empty state
  /// does not pay for the JSON decode inside a frame.
  nonisolated static func preload() {
    _ = files
  }

  @MainActor
  static func named(_ name: String) -> MemoraLiveDrawing? {
    if let drawing = cache[name] { return drawing }
    guard let file = files[name] else { return nil }
    let scale = 1 / file.u
    let layers = file.l.map { layer in
      let parts = layer.p.map {
        Part(path: Path(MemoraHandPath.cgPath($0.d, scale: scale)), fill: $0.f, stroke: $0.s, lineWidth: $0.w)
      }
      let motions = layer.m.map { motion in
        let guide = Path(MemoraHandPath.cgPath(motion.d ?? "", scale: scale))
        return Motion(kind: motion.k,
               origin: CGPoint(x: motion.o?.first ?? 0, y: motion.o?.last ?? 0),
               steps: motion.s.filter { $0.count > 5 },
               guide: guide,
               guideLength: Self.pathLength(guide.cgPath),
               guideWidth: motion.w ?? 0,
               isOnce: motion.once ?? false,
               startsAfter: motion.after ?? 0)
      }
      let bounds = parts.reduce(CGRect.null) { $0.union($1.path.boundingRect) }
      return Layer(parts: parts, motions: motions, bounds: bounds)
    }
    let drawing = MemoraLiveDrawing(size: CGSize(width: file.w, height: file.h), period: file.t, layers: layers)
    cache[name] = drawing
    return drawing
  }

  private nonisolated static func pathLength(_ path: CGPath) -> CGFloat {
    var total: CGFloat = 0
    var current = CGPoint.zero
    var start = CGPoint.zero
    path.applyWithBlock { elementPointer in
      let element = elementPointer.pointee
      let points = element.points
      switch element.type {
      case .moveToPoint:
        current = points[0]
        start = current
      case .addLineToPoint:
        let next = points[0]
        total += hypot(next.x - current.x, next.y - current.y)
        current = next
      case .addQuadCurveToPoint:
        let control = points[0], next = points[1]
        var previous = current
        for step in 1...4 {
          let t = CGFloat(step) / 4, u = 1 - t
          let point = CGPoint(
            x: u * u * current.x + 2 * u * t * control.x + t * t * next.x,
            y: u * u * current.y + 2 * u * t * control.y + t * t * next.y)
          total += hypot(point.x - previous.x, point.y - previous.y)
          previous = point
        }
        current = next
      case .addCurveToPoint:
        let control1 = points[0], control2 = points[1], next = points[2]
        var previous = current
        for step in 1...8 {
          let t = CGFloat(step) / 8, u = 1 - t
          let point = CGPoint(
            x: u * u * u * current.x + 3 * u * u * t * control1.x
              + 3 * u * t * t * control2.x + t * t * t * next.x,
            y: u * u * u * current.y + 3 * u * u * t * control1.y
              + 3 * u * t * t * control2.y + t * t * t * next.y)
          total += hypot(point.x - previous.x, point.y - previous.y)
          previous = point
        }
        current = next
      case .closeSubpath:
        total += hypot(start.x - current.x, start.y - current.y)
        current = start
      @unknown default:
        break
      }
    }
    return total
  }
}
