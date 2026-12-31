import Foundation

/// The lines around a summary's lists: why something was decided, who said it
/// and where, when a subject came up, and what nobody asked. Everything is read
/// from the facts already kept with the summary; nothing is written here.
struct SummaryNoteDetails: Equatable, Sendable {
  struct Source: Hashable, Identifiable, Sendable {
    var segmentID: UUID
    var speaker: String
    var time: TimeInterval
    var id: UUID { segmentID }
  }

  struct Reason: Hashable, Sendable {
    var label: String
    var text: String
  }

  struct Entry: Equatable, Sendable {
    var reasons: [Reason] = []
    var sources: [Source] = []
  }

  /// Keyed by the statement as it is shown in the list.
  var entries: [String: Entry] = [:]
  /// Where each `##` heading of the text was first talked about.
  var headings: [String: Source] = [:]
  /// Everyone who speaks in the record, for the faces beside their words.
  var voices: [String] = []
  var topicCount = 0
  /// Everyone quoted in the lists, so no two of them share a face.
  var speakers: [String] = []
  var missing: [String] = []

  static let maximumReasons = 3
  static let maximumSources = 2

  static func make(for meeting: Meeting) -> SummaryNoteDetails {
    guard let version = meeting.activeSummaryVersion else { return SummaryNoteDetails() }
    var result = make(decisions: meeting.decisions, questions: meeting.openQuestions, markdown: meeting.summary,
                knowledge: version.knowledge, sceneID: version.presentation?.sceneID, transcript: meeting.transcript)
    var seen = Set<String>()
    result.voices = meeting.transcript.map(\.speaker).filter { !$0.isEmpty && seen.insert($0).inserted }
    return result
  }

  static func make(decisions: [String], questions: [String], markdown: String, knowledge: SummaryKnowledge?,
                   sceneID: String?, transcript: [TranscriptSegment]) -> SummaryNoteDetails {
    var result = SummaryNoteDetails()
    guard let knowledge else { return result }
    let visible = knowledge.facts.filter { $0.status.isVisible }
    let needed = Set(visible.flatMap { ($0.sourceReferences ?? []).compactMap { UUID(uuidString: $0.sourceSegmentID) } })
    var segments: [String: TranscriptSegment] = [:]
    for segment in transcript where needed.contains(segment.id) { segments[segment.id.uuidString] = segment }

    func sources(_ facts: [SummaryKnowledge.Fact]) -> [Source] {
      var seen = Set<UUID>()
      return facts.flatMap { $0.sourceReferences ?? [] }.compactMap { reference -> Source? in
        guard let segment = segments[reference.sourceSegmentID], segment.text.contains(reference.quote),
              seen.insert(segment.id).inserted else { return nil }
        return Source(segmentID: segment.id, speaker: segment.speaker, time: segment.timestamp)
      }
    }

    let byID = Dictionary(visible.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    for (statements, categories) in [(decisions, [SummaryKnowledge.Category.decision, .agreement]),
                                     (questions, [.openQuestion, .issue])] {
      for statement in statements {
        let key = textKey(statement)
        guard let fact = visible.first(where: { categories.contains($0.category) && textKey($0.content) == key }) else { continue }
        // The link may be written on either end.
        let linked = (fact.relatedFactIDs ?? []).compactMap { byID[$0] }
          + visible.filter { $0.relatedFactIDs?.contains(fact.id) == true }
        var seen: Set<String> = [key]
        let reasons = linked.compactMap { other -> Reason? in
          guard let label = label(other.category), seen.insert(textKey(other.content)).inserted else { return nil }
          return Reason(label: label, text: other.content)
        }
        result.entries[statement] = Entry(reasons: Array(reasons.prefix(maximumReasons)),
                                          sources: Array(sources([fact]).prefix(maximumSources)))
      }
    }

    let titles = headings(in: markdown)
    result.topicCount = titles.count
    for topic in knowledge.topics {
      guard let title = titles.first(where: { textKey($0) == textKey(topic.title) }) else { continue }
      let found = sources(visible.filter { $0.relatedTopicID == topic.id })
      if let first = found.min(by: { $0.time < $1.time }) { result.headings[title] = first }
    }

    var named = Set<String>()
    result.speakers = (decisions + questions).compactMap { result.entries[$0] }.flatMap(\.sources).map(\.speaker)
      .filter { named.insert($0).inserted }

    if let sceneID, SummaryPresentationPrompt.scenesWithMissingQuestions.contains(sceneID) {
      var seen = Set<String>()
      result.missing = knowledge.coverage.filter { $0.status == .notMentioned && $0.aspect.count <= 24 }
        .map(\.aspect).filter { seen.insert(textKey($0)).inserted }.prefix(5).map { $0 }
    }
    return result
  }

  private static func label(_ category: SummaryKnowledge.Category) -> String? {
    switch category {
    case .rationale, .background: "理由"
    case .constraint, .dependency: "条件"
    case .alternative: "代わりに"
    case .rejectedOption: "見送り"
    case .disagreement: "反対"
    case .risk: "心配"
    default: nil
    }
  }

  static func headings(in markdown: String) -> [String] {
    var fenced = false
    return markdown.components(separatedBy: "\n").compactMap { line in
      if line.hasPrefix("```") || line.hasPrefix("~~~") { fenced.toggle(); return nil }
      guard !fenced, line.hasPrefix("## ") else { return nil }
      return String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
    }
  }

  static func textKey(_ text: String) -> String {
    text.precomposedStringWithCompatibilityMapping.lowercased()
      .filter { !$0.isWhitespace && !"、。,.・*「」".contains($0) }
  }
}
