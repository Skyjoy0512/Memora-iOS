import Foundation

/// How much silence stands in for audio the microphone never delivered, so the
/// transcript, the markers and the clock keep pointing at the right moment.
enum RecordingGapFill {
  /// A longer hole is a stopped input, not a skip. The timeline then carries on
  /// from the next buffer instead of flooding the writer with silence.
  static let maximumSeconds = 3.0

  /// Sizes of the silent buffers to write, none larger than `chunk`.
  static func chunks(missing: Int64, sourceRate: Double, targetRate: Double, chunk: Int) -> [Int] {
    guard missing > 0, chunk > 0, sourceRate.isFinite, sourceRate > 0,
          targetRate.isFinite, targetRate > 0 else { return [] }
    let seconds = Double(missing) / sourceRate
    guard seconds <= maximumSeconds else { return [] }
    var remaining = Int((seconds * targetRate).rounded())
    var sizes: [Int] = []
    while remaining > 0 {
      let size = min(remaining, chunk)
      sizes.append(size)
      remaining -= size
    }
    return sizes
  }
}
