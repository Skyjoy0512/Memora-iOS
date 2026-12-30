import Foundation

/// One voice the analysis told apart in a record, with a few lines to listen to.
struct SpeakerVoice: Identifiable, Equatable, Sendable {
  var id: String
  var seconds: TimeInterval
  var lineCount: Int
  /// The name the person gave it, or nil while it is still "話者1".
  var name: String?
  /// Clear lines to recognise the voice by, best first.
  var samples: [TranscriptSegment]

  static func inRecord(_ transcript: [TranscriptSegment]) -> [SpeakerVoice] {
    var order: [String] = []
    var lines: [String: [TranscriptSegment]] = [:]
    for segment in transcript {
      guard let id = segment.speakerID, !id.isEmpty else { continue }
      if lines[id] == nil { order.append(id) }
      lines[id, default: []].append(segment)
    }
    return order.map { id in
      let all = lines[id] ?? []
      // One corrected line does not name the whole voice.
      let unnamed = all.filter { $0.identificationStatus != .manual }
      let own = unnamed.isEmpty ? all : unnamed
      return SpeakerVoice(id: id, seconds: own.reduce(0) { $0 + length($1) }, lineCount: own.count,
        name: unnamed.isEmpty ? all.first?.speaker : nil,
        samples: Array(own.filter { (2...20).contains(length($0)) && $0.text.count >= 6 }
          .sorted { score($0) > score($1) }.prefix(3)))
    }
  }

  static func length(_ segment: TranscriptSegment) -> TimeInterval {
    guard let end = segment.endTime, end.isFinite, segment.timestamp.isFinite else { return 0 }
    return max(0, end - segment.timestamp)
  }

  /// Long enough to know someone by, short enough to hear in one go.
  private static func score(_ segment: TranscriptSegment) -> Double {
    let seconds = length(segment)
    return min(seconds, 7) - max(0, seconds - 10)
  }

  /// The stretches to learn a voice from: its longest lines, up to `target`
  /// seconds. Nil when there is too little to learn from.
  static func clipSpans(of id: String, in transcript: [TranscriptSegment],
                        target: TimeInterval = 32, minimum: TimeInterval = 10) -> [SpeakerInterval]? {
    var total = 0.0
    var spans: [SpeakerInterval] = []
    for segment in transcript.filter({ $0.speakerID == id && length($0) >= 2 }).sorted(by: { length($0) > length($1) }) {
      guard total < target, let end = segment.endTime else { break }
      let take = min(length(segment), target - total)
      guard take >= 1 else { break }
      spans.append(SpeakerInterval(speakerID: id, start: segment.timestamp, end: min(end, segment.timestamp + take)))
      total += take
    }
    return total >= minimum ? spans.sorted { $0.start < $1.start } : nil
  }
}
