import Foundation

/// The three questions the day closes with. An answer keeps the
/// words of its question, so the recap can show both together.
enum JournalReflectionQuestion {
  static let all = [
    "よかったことは？",
    "気になったことは？",
    "明日に持っていくことは？",
  ]

  /// The newest answer to each question on one day.
  static func answers(in entries: [LifeLogEntry], on date: Date, calendar: Calendar = .current) -> [String: LifeLogEntry] {
    var result: [String: LifeLogEntry] = [:]
    for entry in entries where calendar.isDate(entry.occurredAt, inSameDayAs: date) {
      guard let question = entry.promptQuestion, all.contains(question) else { continue }
      if let known = result[question], known.occurredAt >= entry.occurredAt { continue }
      result[question] = entry
    }
    return result
  }
}
