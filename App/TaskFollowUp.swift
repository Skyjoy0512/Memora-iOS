import Foundation

/// A task from an earlier note that this meeting talked about again, so it is
/// worth asking whether it is done. Nothing is completed without an answer.
struct TaskFollowUp: Identifiable, Equatable, Sendable {
  var taskID: UUID
  var title: String
  var speaker: String
  var quote: String
  var time: TimeInterval
  /// The line sounds finished, so 「終わった」 is offered as the darker button.
  /// It never answers by itself.
  var soundsDone: Bool
  var id: UUID { taskID }

  static let limit = 3
  private static let doneWords = ["できました", "できた", "終わり", "終わった", "済み", "済ませ", "送りました", "決まりました", "完了"]
  private static let openWords = ["まだ", "これから", "できていない", "終わっていない", "1つは", "一つは", "途中"]

  static func find(tasks: [(id: UUID, title: String)], in transcript: [TranscriptSegment],
                   answered: Set<UUID>) -> [Self] {
    tasks.filter { !answered.contains($0.id) }.compactMap { task -> Self? in
      let wanted = pieces(task.title)
      guard wanted.count >= 2 else { return nil }
      let scored = transcript.map { ($0, pieces($0.text).intersection(wanted).count) }
      // Two shared pieces can be chance in a long title, so ask for a third of it.
      let needed = max(2, wanted.count / 3)
      guard let best = scored.filter({ $0.1 >= needed }).max(by: { $0.1 < $1.1 })?.0 else { return nil }
      let text = best.text.trimmingCharacters(in: .whitespacesAndNewlines)
      let isOpen = openWords.contains { text.contains($0) }
      return Self(taskID: task.id, title: task.title, speaker: best.speaker,
                  quote: text.count > 60 ? text.prefix(59) + "…" : text, time: best.timestamp,
                  soundsDone: !isOpen && doneWords.contains { text.contains($0) })
    }.prefix(limit).map(\.self)
  }

  private static func pieces(_ text: String) -> Set<String> {
    let letters = Array(text.lowercased().filter { $0.isLetter || $0.isNumber })
    guard letters.count >= 2 else { return [] }
    let common: Set<String> = ["する", "した", "して", "ます", "です", "まで", "から", "こと", "ため", "まし", "ませ", "にし"]
    return Set((0..<(letters.count - 1)).map { String(letters[$0...($0 + 1)]) }).subtracting(common)
  }
}
