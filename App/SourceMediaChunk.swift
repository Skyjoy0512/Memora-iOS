import Foundation

struct SourceMediaChunk: Sendable {
  static let maximumDuration: TimeInterval = 24 * 60 * 60
  /// Five minutes: short enough that the screen can say how far it has got.
  static let durationPerChunk: TimeInterval = 5 * 60
  /// Heard on both sides of a cut, so a word spoken across it is not halved.
  static let overlap: TimeInterval = 4

  var start: TimeInterval
  var duration: TimeInterval

  static func plan(duration: TimeInterval) throws -> [Self] {
    guard duration.isFinite, duration > 0, duration <= maximumDuration else {
      throw SourceMediaFailure.invalidDuration
    }
    var chunks: [Self] = []
    var start: TimeInterval = 0
    while start < duration {
      let length = min(durationPerChunk, duration - start)
      chunks.append(Self(start: start, duration: length))
      start += length
    }
    return chunks
  }

  /// What the recogniser listens to for this chunk.
  func padded(within total: TimeInterval) -> Self {
    let from = max(0, start - Self.overlap)
    return Self(start: from, duration: min(total, start + duration + Self.overlap) - from)
  }

  /// The lines that belong to this chunk, timed from its start. A line on a cut
  /// is heard by both sides; the side holding its middle keeps it, whole.
  func owned(_ heard: [TranscriptSegment], from padded: Self, total: TimeInterval) throws -> [TranscriptSegment] {
    let lead = start - padded.start
    return try heard.compactMap { segment in
      guard segment.timestamp.isFinite, segment.timestamp >= 0, segment.timestamp <= padded.duration + 1,
            segment.endTime.map({ $0.isFinite && $0 >= segment.timestamp && $0 <= padded.duration + 1 }) ?? true else {
        throw SourceMediaFailure.invalidTranscript
      }
      let from = segment.timestamp - lead
      let to = (segment.endTime ?? segment.timestamp) - lead
      let middle = (from + to) / 2
      guard middle >= 0 || start == 0, middle < duration || start + duration >= total else { return nil }
      var segment = segment
      segment.timestamp = min(max(from, 0), duration)
      segment.endTime = segment.endTime.map { _ in min(max(to, segment.timestamp), duration) }
      return segment
    }
  }
}
