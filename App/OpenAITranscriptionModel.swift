import Foundation

/// The OpenAI file-transcription model. `whisper-1` returns a time for every
/// sentence, which seeking and speaker names rely on. `gpt-transcribe` returns
/// text only, so it is used when the person turns it on, and for everyone from
/// shortly before OpenAI stops the older model on 26 February 2027.
enum OpenAITranscriptionModel: String, Sendable {
  case gptTranscribe = "gpt-transcribe"
  case whisper1 = "whisper-1"

  static let triesNewModelKey = "memora.transcription.openAI.triesNewModel"
  /// 20 February 2027, 00:00 UTC.
  static let switchDate = Date(timeIntervalSince1970: 1_803_081_600)

  static var active: Self { active(at: .now, defaults: .standard) }

  static func active(at date: Date, defaults: UserDefaults) -> Self {
    date >= switchDate || defaults.bool(forKey: triesNewModelKey) ? .gptTranscribe : .whisper1
  }
}

/// Cuts a recording into the pieces that are sent. The answer has no times, so
/// each piece becomes one line: it should hold one person's words, and never
/// end inside a word.
enum CloudTranscriptionChunkPlan {
  static let maximumDuration: TimeInterval = 20
  /// Shorter pieces lose the sentence around a word, and with it accuracy.
  static let minimumDuration: TimeInterval = 4
  /// How finely loudness is measured.
  static let levelStep: TimeInterval = 0.05
  private static let pause: TimeInterval = 0.5

  /// `levels` is the loudness in decibels, one value per `step`. A piece ends
  /// in the middle of the first real pause after the minimum; with no pause it
  /// ends at the quietest moment of the second half.
  static func plan(levels: [Float], step: TimeInterval = levelStep, duration: TimeInterval) -> [SourceMediaChunk] {
    guard duration.isFinite, duration > 0, step > 0, !levels.isEmpty, levels.allSatisfy(\.isFinite) else {
      return plan(duration: duration)
    }
    let sorted = levels.sorted()
    // Well below the voices. In a room too noisy for that there is no pause to
    // find, and the quietest moment is used instead.
    let limit = sorted[sorted.count * 9 / 10] - 15
    let smallest = Int(minimumDuration / step), largest = Int(maximumDuration / step)
    let pauseLength = max(1, Int(pause / step))
    var pieces: [SourceMediaChunk] = []
    var start = 0
    while levels.count - start > largest {
      let end = start + largest
      var cut: Int?
      var run = 0
      for index in (start + smallest)..<end {
        run = levels[index] <= limit ? run + 1 : 0
        if run == pauseLength { cut = index - pauseLength / 2; break }
      }
      let next = cut ?? quietest(levels, in: (start + largest / 2)..<end)
      pieces.append(.init(start: Double(start) * step, duration: Double(next - start) * step))
      start = next
    }
    let from = Double(start) * step
    if duration - from > 0.05 { pieces.append(.init(start: from, duration: min(duration - from, maximumDuration))) }
    return pieces
  }

  /// Leaves out the pieces in which nobody speaks: a model asked about silence
  /// answers with a sentence nobody said.
  static func spoken(_ pieces: [SourceMediaChunk], in timeline: VoiceActivityTimeline) -> [SourceMediaChunk] {
    pieces.filter { piece in
      timeline.ranges.contains { $0.start < piece.start + piece.duration && $0.start + $0.duration > piece.start }
    }
  }

  private static func quietest(_ levels: [Float], in range: Range<Int>) -> Int {
    let width = 4
    return range.dropLast(width).min { a, b in
      levels[a..<(a + width)].reduce(0, +) < levels[b..<(b + width)].reduce(0, +)
    }.map { $0 + width / 2 } ?? range.upperBound
  }

  static func plan(duration: TimeInterval, maximum: TimeInterval = maximumDuration) -> [SourceMediaChunk] {
    guard duration.isFinite, duration > 0, maximum.isFinite, maximum > 0 else { return [] }
    return stride(from: 0, to: duration, by: maximum).map {
      SourceMediaChunk(start: $0, duration: min(maximum, duration - $0))
    }
  }

  /// A busy or briefly unreachable server is worth asking again; a refused key
  /// or an unknown model is not.
  static func retryDelay(status: Int, retryAfter: String?, attempt: Int) -> TimeInterval? {
    guard attempt < 3, status == 429 || (500...599).contains(status) else { return nil }
    let asked = retryAfter.flatMap(Double.init) ?? 0
    return min(30, max(asked, pow(2, Double(attempt))))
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
