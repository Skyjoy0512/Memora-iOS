import CoreGraphics
import Foundation

/// A drawing exported frame by frame from the approved design canvas. Colours
/// are roles, so one file serves light and dark.
struct MemoraFrameClip: Decodable, Sendable {
  var name: String
  var fps: Double
  var width: CGFloat
  var height: CGFloat
  /// Path numbers are stored multiplied by this value.
  var unit: CGFloat
  var paths: [String]
  /// Each layer is `[path, fill, stroke, lineWidth, opacity]`; roles are
  /// 0 = none, 1 = ink, 2 = paper.
  var frames: [[[Double]]]
  /// First and last frame of the closing part, when the clip has one.
  var finish: [Int]?

  static func load(_ name: String, bundle: Bundle = .main) -> MemoraFrameClip? {
    guard let url = bundle.url(forResource: name, withExtension: "json"),
          let data = try? Data(contentsOf: url) else { return nil }
    return try? JSONDecoder().decode(MemoraFrameClip.self, from: data)
  }
}
