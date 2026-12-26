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
    guard let url = Bundle.main.url(forResource: "memora-live", withExtension: "json"),
          let data = try? Data(contentsOf: url) else { return [:] }
    return (try? JSONDecoder().decode([String: File].self, from: data)) ?? [:]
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
        Motion(kind: motion.k,
               origin: CGPoint(x: motion.o?.first ?? 0, y: motion.o?.last ?? 0),
               steps: motion.s.filter { $0.count > 5 },
               guide: Path(MemoraHandPath.cgPath(motion.d ?? "", scale: scale)),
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
}
