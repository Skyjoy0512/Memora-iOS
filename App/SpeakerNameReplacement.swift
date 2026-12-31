import Foundation

/// A summary written before the voices had names says "話者1". When that voice
/// gets a name, the summary follows it. Only the app's own labels are replaced:
/// a name the person or the model wrote is never touched.
enum SpeakerNameReplacement {
  /// Old label to new name, for labels no line carries any more.
  static func changes(before: [TranscriptSegment], after: [TranscriptSegment]) -> [String: String] {
    let remaining = Set(after.map(\.speaker))
    var found: [String: Set<String>] = [:]
    for (old, new) in zip(before, after) where old.id == new.id && old.speaker != new.speaker {
      guard isGenerated(old.speaker), !remaining.contains(old.speaker) else { continue }
      found[old.speaker, default: []].insert(new.speaker)
    }
    // One label that turned into two people cannot be replaced in a sentence.
    return found.compactMapValues { $0.count == 1 ? $0.first : nil }
  }

  static func isGenerated(_ label: String) -> Bool {
    for prefix in ["話者", "Speaker "] where label.hasPrefix(prefix) {
      let number = label.dropFirst(prefix.count)
      if !number.isEmpty, number.allSatisfy({ $0.isASCII && ($0.isNumber || $0.isUppercase) }) { return true }
    }
    return false
  }

  static func apply(_ changes: [String: String], to text: String) -> String {
    guard !changes.isEmpty else { return text }
    var result = text
    // Longest first, and never inside a longer number: 話者1 is not 話者10.
    for (old, new) in changes.sorted(by: { $0.key.count > $1.key.count }) where result.contains(old) {
      var output = "", rest = result[...]
      while let range = rest.range(of: old) {
        output += rest[..<range.lowerBound]
        let next = rest[range.upperBound...].first
        output += next.map { $0.isASCII && ($0.isNumber || $0.isLetter) } == true ? old : new
        rest = rest[range.upperBound...]
      }
      result = output + rest
    }
    return result
  }

  /// Brings the summary along after the names of a transcript changed.
  static func follow(before: [TranscriptSegment], in record: inout Meeting) {
    let changes = changes(before: before, after: record.transcript)
    let index = record.summaryVersions.firstIndex { $0.id == record.activeSummaryVersionID }
    // The names changed, not what was said, so a version that belonged to the
    // transcript still does, and keeps its reasons and pictures.
    if let index, let print = record.summaryVersions[index].sourceFingerprint, print == SummaryEvidence.fingerprint(before) {
      record.summaryVersions[index].sourceFingerprint = SummaryEvidence.fingerprint(record.transcript)
    }
    guard !changes.isEmpty else { return }
    func text(_ value: String) -> String { apply(changes, to: value) }
    record.summary = text(record.summary)
    record.keyPoints = record.keyPoints.map(text)
    record.decisions = record.decisions.map(text)
    record.openQuestions = record.openQuestions.map(text)
    guard let index else { return }
    var version = record.summaryVersions[index]
    version.markdown = text(version.markdown)
    version.keyPoints = version.keyPoints.map(text)
    version.decisions = version.decisions.map(text)
    version.openQuestions = version.openQuestions.map(text)
    for section in version.sections.indices {
      version.sections[section].title = text(version.sections[section].title)
      version.sections[section].content = text(version.sections[section].content)
    }
    if var knowledge = version.knowledge {
      // Quotes stay word for word: they are what was said.
      for topic in knowledge.topics.indices { knowledge.topics[topic].title = text(knowledge.topics[topic].title) }
      for fact in knowledge.facts.indices { knowledge.facts[fact].content = text(knowledge.facts[fact].content) }
      version.knowledge = knowledge
    }
    if var presentation = version.presentation {
      presentation.line = presentation.line.map(text)
      presentation.note = presentation.note.map(text)
      for view in presentation.views.indices {
        presentation.views[view].title = text(presentation.views[view].title)
        for item in presentation.views[view].items.indices {
          var value = presentation.views[view].items[item]
          value.label = value.label.map(text)
          value.group = value.group.map(text)
          value.note = value.note.map(text)
          if presentation.views[view].kind != .quote { value.value = value.value.map(text) }
          presentation.views[view].items[item] = value
        }
      }
      version.presentation = presentation
    }
    record.summaryVersions[index] = version
  }
}
