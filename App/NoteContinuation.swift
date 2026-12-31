import Foundation

/// Tells whether a note carries on from an earlier one by what was said: the
/// same subjects and the same people. A wrong link would mix two companies'
/// notes, so only a clear match links by itself and a weaker one is asked about.
enum NoteContinuation {
  struct Note: Sendable {
    var id: UUID
    var date: Date
    /// The title with dates and numbers removed.
    var titleKey: String
    /// People named by the person, without the person themselves.
    var people: Set<String>
    /// Subjects of the summary, in its own words.
    var topics: [String]
    var refused: Set<UUID> = []
  }

  enum Answer: Equatable, Sendable {
    case link(UUID)
    case ask(UUID)
    case none
  }

  /// Older than this, an unrelated conversation about the same subject is more
  /// likely than the next meeting.
  static let window: TimeInterval = 60 * 24 * 60 * 60

  static func answer(for note: Note, among earlier: [Note]) -> Answer {
    let scored = earlier.compactMap { other -> (note: Note, score: Int, isClear: Bool)? in
      guard other.id != note.id, other.date < note.date, note.date.timeIntervalSince(other.date) <= window,
            !note.refused.contains(other.id) else { return nil }
      let people = note.people.intersection(other.people).count
      let topics = sharedTopics(note.topics, other.topics)
      let title = isSameTitle(note.titleKey, other.titleKey)
      let isClear = (topics >= 2 && people >= 1) || (title && topics >= 1 && people >= 1)
      let isLikely = topics >= 2 || (title && people >= 1) || (topics >= 1 && people >= 2)
      guard isClear || isLikely else { return nil }
      return (other, topics * 3 + people * 2 + (title ? 3 : 0), isClear)
    }
    guard let best = scored.max(by: { left, right in
      if left.isClear != right.isClear { return !left.isClear }
      return left.score == right.score ? left.note.date < right.note.date : left.score < right.score
    }) else { return .none }
    return best.isClear ? .link(best.note.id) : .ask(best.note.id)
  }

  static func sharedTopics(_ left: [String], _ right: [String]) -> Int {
    var rest = right.map(key).filter { !isGeneric($0) }
    var count = 0
    for topic in left.map(key) where !isGeneric(topic) {
      guard let match = rest.firstIndex(where: { isSame(topic, $0) }) else { continue }
      rest.remove(at: match)
      count += 1
    }
    return count
  }

  static func isSame(_ left: String, _ right: String) -> Bool {
    let left = key(left), right = key(right)
    if left == right { return !left.isEmpty }
    // Two-letter subjects ("予算" and "予定") share a letter without being alike.
    guard left.count >= 3, right.count >= 3 else { return false }
    let a = pairs(left), b = pairs(right)
    return Double(a.intersection(b).count * 2) / Double(a.count + b.count) >= 0.6
  }

  /// Whether the words name a subject, not just the kind of meeting.
  static func isSubject(_ text: String) -> Bool { !isGeneric(key(text)) }

  private static func isSameTitle(_ left: String, _ right: String) -> Bool {
    left.count >= 3 && right.count >= 3 && !isGeneric(key(left)) && isSame(left, right)
  }

  /// Headings every meeting has say nothing about which meeting it is.
  private static func isGeneric(_ key: String) -> Bool {
    key.count < 2 || ["会議", "打ち合わせ", "打合せ", "定例", "定例会議", "ミーティング", "面談", "相談", "進捗", "今後", "その他",
      "課題", "概要", "共有事項", "次回", "予定", "雑談", "確認", "連絡事項", "無題の記録", "無題のノート", "次回予定", "今後予定"].contains(key)
  }

  static func key(_ text: String) -> String {
    text.precomposedStringWithCompatibilityMapping.lowercased()
      .filter { !$0.isWhitespace && !"、。,.・*「」()の".contains($0) }
  }

  private static func pairs(_ text: String) -> Set<String> {
    let letters = Array(text)
    guard letters.count > 1 else { return Set([text]) }
    return Set((0..<(letters.count - 1)).map { String(letters[$0...($0 + 1)]) })
  }
}
