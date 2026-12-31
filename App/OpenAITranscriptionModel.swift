import Foundation

/// The OpenAI file-transcription model. `whisper-1` stays in the code until
/// the person has checked the newer model with their own key; switch here.
enum OpenAITranscriptionModel: String, Sendable {
  case gptTranscribe = "gpt-transcribe"
  case whisper1 = "whisper-1"

  static let active: OpenAITranscriptionModel = .gptTranscribe

  var usesSegmentTimestamps: Bool { self == .whisper1 }
}

/// A recording is sent in windows of at most 20 seconds. A cut is placed at a
/// voice pause when the speech detection gives one; a continuous utterance is
/// cut at the limit. Each window's start becomes the segment's time.
enum CloudTranscriptionChunkPlan {
  static let maximumDuration: TimeInterval = 20

  static func plan(timeline: VoiceActivityTimeline, maximum: TimeInterval = maximumDuration) -> [SourceMediaChunk] {
    guard maximum.isFinite, maximum > 0 else { return [] }
    var pieces: [SourceMediaChunk] = []
    for range in timeline.ranges.sorted(by: { $0.start < $1.start })
      where range.start.isFinite && range.duration.isFinite && range.duration > 0 {
      var start = max(0, range.start)
      let end = start + range.duration
      while start < end {
        let next = min(end, start + maximum)
        if next > start { pieces.append(SourceMediaChunk(start: start, duration: next - start)) }
        start = next
      }
    }
    guard let first = pieces.first else { return [] }
    var merged: [SourceMediaChunk] = []
    var current = first
    for piece in pieces.dropFirst() {
      let nextEnd = max(current.start + current.duration, piece.start + piece.duration)
      if nextEnd - current.start <= maximum + 0.000_1 {
        current.duration = nextEnd - current.start
      } else {
        merged.append(current)
        current = piece
      }
    }
    merged.append(current)
    return merged
  }

  static func plan(duration: TimeInterval, maximum: TimeInterval = maximumDuration) -> [SourceMediaChunk] {
    guard duration.isFinite, duration > 0, maximum.isFinite, maximum > 0 else { return [] }
    var chunks: [SourceMediaChunk] = []
    var start: TimeInterval = 0
    while start < duration {
      let end = min(duration, start + maximum)
      chunks.append(SourceMediaChunk(start: start, duration: end - start))
      start = end
    }
    return chunks
  }

  /// The API rejects a keyword containing a line break or angle bracket.
  static func keywords(_ vocabulary: [String]) -> [String] {
    var seen = Set<String>()
    var keywords: [String] = []
    for raw in vocabulary {
      let cleaned = raw
        .replacingOccurrences(of: "\r", with: " ")
        .replacingOccurrences(of: "\n", with: " ")
        .replacingOccurrences(of: "<", with: " ")
        .replacingOccurrences(of: ">", with: " ")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      guard !cleaned.isEmpty, seen.insert(cleaned).inserted else { continue }
      keywords.append(cleaned)
    }
    return keywords
  }
}
