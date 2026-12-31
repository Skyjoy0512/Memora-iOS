import Foundation

/// One word a person corrected in a transcript: what was heard, and what it
/// should be. Found by comparing the line before and after the edit.
struct TranscriptWordChange: Identifiable, Equatable, Sendable {
  var heard: String
  var correct: String
  var segmentID: UUID
  var id: UUID { segmentID }

  static let maximumLength = 24

  /// Only one replaced piece counts. Rewriting a whole sentence, adding words
  /// or removing them says nothing about how a word was misheard.
  static func between(_ old: String, _ new: String, segmentID: UUID) -> Self? {
    let before = Array(old.trimmingCharacters(in: .whitespacesAndNewlines))
    let after = Array(new.trimmingCharacters(in: .whitespacesAndNewlines))
    guard before != after, !before.isEmpty, !after.isEmpty else { return nil }
    var start = 0
    while start < min(before.count, after.count), before[start] == after[start] { start += 1 }
    var end = 0
    while end < min(before.count, after.count) - start, before[before.count - 1 - end] == after[after.count - 1 - end] { end += 1 }
    // Half a word is not a word: widen to its ends, in both lines alike.
    while start > 0, isInsideWord(before[start - 1], before.indices.contains(start) ? before[start] : after[start]) { start -= 1 }
    while end > 0, isInsideWord(before[before.count - end], before[max(0, before.count - end - 1)]) { end -= 1 }
    guard start + end < before.count, start + end < after.count else { return nil }
    let heard = String(before[start..<(before.count - end)]).trimmingCharacters(in: .whitespaces)
    let correct = String(after[start..<(after.count - end)]).trimmingCharacters(in: .whitespaces)
    let stops = CharacterSet(charactersIn: "、。！？\n")
    guard (2...maximumLength).contains(heard.count), (1...maximumLength).contains(correct.count),
          heard.rangeOfCharacter(from: stops) == nil, correct.rangeOfCharacter(from: stops) == nil else { return nil }
    return Self(heard: heard, correct: correct, segmentID: segmentID)
  }

  static func segments(in transcript: [TranscriptSegment], containing heard: String, except id: UUID) -> [TranscriptSegment] {
    transcript.filter { $0.id != id && TranscriptCorrections.contains(heard, in: $0.text) }
  }

  /// Asked about when the same mistake is elsewhere in the note, or when the
  /// new word looks like a name. A changed ending is just an edit.
  func isWorthAsking(in transcript: [TranscriptSegment]) -> Bool {
    let kinds = correct.map(TranscriptCorrections.kind)
    let isName = correct.count >= 2 && !kinds.contains(.hiragana) && !kinds.contains(.other)
      && !correct.allSatisfy(\.isNumber)
    return isName || !Self.segments(in: transcript, containing: heard, except: segmentID).isEmpty
  }

  /// Kanji, kana, katakana and Latin runs each read as one word.
  private static func isInsideWord(_ left: Character, _ right: Character) -> Bool {
    let kind = TranscriptCorrections.kind(left)
    return kind != .other && kind != .hiragana && kind == TranscriptCorrections.kind(right)
  }
}
