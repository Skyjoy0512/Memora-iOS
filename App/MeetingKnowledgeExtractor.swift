import Foundation

/// The local half of knowledge extraction. It reads what the record already
/// holds — the summary's decisions, open questions, key points and the validated
/// per-summary facts with their source references — and turns it into candidates
/// with evidence bound to real segments. It never calls a model, and it leaves
/// a section empty rather than inventing one.
enum MeetingKnowledgeExtractor {
  static let maximumCandidates = 120

  /// The lists a summary already holds. A record whose structured arrays are
  /// empty (an imported summary, an older record) can pass the lists parsed
  /// from the summary document instead of being treated as having none.
  struct SummaryLists {
    var decisions: [String]
    var openQuestions: [String]
    var keyPoints: [String]
  }

  /// A summary fallback may join a nested reason to its parent with " ／ " and
  /// keep emphasis markers. The knowledge value is the sentence itself; the
  /// original summary keeps the reason. White space is removed for comparison,
  /// so a clean sentence still resolves to its source.
  static func cleanedSummaryItems(_ items: [String]) -> [String] {
    items.compactMap { item in
      let head = item.components(separatedBy: " ／ ").first ?? item
      let cleaned = head.replacingOccurrences(of: "**", with: "")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      return cleaned.isEmpty ? nil : cleaned
    }
  }

  static func candidates(for meeting: Meeting, revision: String,
                         lists: SummaryLists? = nil,
                         now: Date = .now) -> [KnowledgeCandidate] {
    candidates(for: MeetingKnowledgeSource(meeting: meeting), revision: revision,
               lists: lists, now: now)
  }

  /// `normalizedSearchableText` lets a caller that already normalised the
  /// record's text hand it in, so a record with many candidates does not
  /// re-normalise the whole transcript for every quote.
  static func candidates(for source: MeetingKnowledgeSource, revision: String,
                         lists: SummaryLists? = nil,
                         normalizedSearchableText: String? = nil,
                         now: Date = .now) -> [KnowledgeCandidate] {
    var candidates: [KnowledgeCandidate] = []
    var seen: Set<String> = []
    let searchable = normalizedSearchableText ?? KnowledgeEvidenceRule.normalized(source.searchableText)

    func add(_ candidate: KnowledgeCandidate) {
      guard candidates.count < maximumCandidates else { return }
      let key = candidate.subjectKey + "\u{1F}" + candidate.normalizedValue + "\u{1F}" + candidate.kind.rawValue
      guard seen.insert(key).inserted else { return }
      candidates.append(candidate)
    }

    func plainEvidence(_ text: String) -> KnowledgeEvidence? {
      let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
      guard cleaned.count >= 4,
            KnowledgeEvidenceRule.excerptOccurs(cleaned, inNormalized: searchable) else { return nil }
      return KnowledgeEvidence(
        sourceType: .meeting,
        sourceID: source.id,
        excerpt: String(cleaned.prefix(1_000)),
        sourceFingerprint: revision,
        sourceRevision: revision,
        recordedAt: source.createdAt,
        extractionVersion: KnowledgeLayer.extractionVersion)
    }

    for decision in lists?.decisions ?? source.decisions {
      guard let evidence = plainEvidence(decision) else { continue }
      add(KnowledgeCandidate(
        kind: .decision,
        subjectKey: "decision:" + KnowledgeSubjectKey.normalized(decision),
        subject: subjectText(decision),
        value: decision,
        status: .active,
        origin: .summaryExtraction,
        effectiveAt: source.createdAt,
        evidence: [evidence],
        relatedPersonIDs: source.participantIDs ?? []))
    }

    for question in lists?.openQuestions ?? source.openQuestions {
      guard let evidence = plainEvidence(question) else { continue }
      add(KnowledgeCandidate(
        kind: .openQuestion,
        subjectKey: "question:" + KnowledgeSubjectKey.normalized(question),
        subject: subjectText(question),
        value: question,
        status: .unresolved,
        origin: .summaryExtraction,
        effectiveAt: source.createdAt,
        evidence: [evidence],
        relatedPersonIDs: source.participantIDs ?? []))
    }

    for point in lists?.keyPoints ?? source.keyPoints {
      guard let evidence = plainEvidence(point) else { continue }
      add(KnowledgeCandidate(
        kind: .fact,
        subjectKey: "fact:" + KnowledgeSubjectKey.normalized(point),
        subject: subjectText(point),
        value: point,
        status: .active,
        origin: .summaryExtraction,
        effectiveAt: source.createdAt,
        evidence: [evidence],
        relatedPersonIDs: source.participantIDs ?? []))
    }

    if let knowledge = source.activeSummaryKnowledge {
      addSummaryKnowledge(knowledge, source: source, revision: revision,
                          searchable: searchable, add: add)
    }
    return candidates
  }

  /// Facts that name a topic share a subject key by topic, so a later meeting's
  /// changed value meets the earlier one. A fact without a topic is keyed by
  /// its own words and never merged automatically.
  private static func addSummaryKnowledge(_ knowledge: SummaryKnowledge, source: MeetingKnowledgeSource,
                                          revision: String, searchable: String,
                                          add: (KnowledgeCandidate) -> Void) {
    var topics: [String: String] = [:]
    for topic in knowledge.topics { topics[topic.id] = topic.title }
    for fact in knowledge.facts {
      guard let kind = kind(for: fact.category),
            let status = status(for: fact.status) else { continue }
      let value = fact.content.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !value.isEmpty else { continue }
      let evidence = factEvidence(fact, source: source, revision: revision, searchable: searchable)
      guard !evidence.isEmpty else { continue }
      let topic = fact.relatedTopicID.flatMap { topics[$0] }
      let subject = topic ?? subjectText(value)
      let subjectKey = topic.map { "topic:" + KnowledgeSubjectKey.normalized($0) + ":" + kind.rawValue }
        ?? kind.rawValue + ":" + KnowledgeSubjectKey.normalized(value)
      add(KnowledgeCandidate(
        kind: kind,
        subjectKey: subjectKey,
        subject: subject,
        value: value,
        status: status,
        origin: .summaryExtraction,
        effectiveAt: source.createdAt,
        evidence: evidence,
        relatedPersonIDs: source.participantIDs ?? []))
    }
  }

  /// Only references that resolve to a real segment and whose quote occurs in
  /// that segment become evidence.
  private static func factEvidence(_ fact: SummaryKnowledge.Fact, source: MeetingKnowledgeSource,
                                   revision: String, searchable: String) -> [KnowledgeEvidence] {
    var evidence: [KnowledgeEvidence] = []
    for reference in fact.sourceReferences ?? [] {
      guard evidence.count < 8, let id = UUID(uuidString: reference.sourceSegmentID),
            let segment = source.segment(id),
            KnowledgeEvidenceRule.excerptOccurs(reference.quote, in: segment.text) else { continue }
      let end = segment.endTime.map { min($0, source.duration) }
      evidence.append(KnowledgeEvidence(
        sourceType: .meeting,
        sourceID: source.id,
        transcriptSegmentID: segment.id,
        audioStartTime: max(0, segment.timestamp),
        audioEndTime: end,
        excerpt: String(reference.quote.prefix(1_000)),
        sourceFingerprint: revision,
        sourceRevision: revision,
        recordedAt: source.createdAt,
        extractionVersion: KnowledgeLayer.extractionVersion))
    }
    if evidence.isEmpty,
       KnowledgeEvidenceRule.excerptOccurs(fact.content, inNormalized: searchable) {
      evidence.append(KnowledgeEvidence(
        sourceType: .meeting,
        sourceID: source.id,
        excerpt: String(fact.content.prefix(1_000)),
        sourceFingerprint: revision,
        sourceRevision: revision,
        recordedAt: source.createdAt,
        extractionVersion: KnowledgeLayer.extractionVersion))
    }
    return evidence
  }

  private static func kind(for category: SummaryKnowledge.Category) -> KnowledgeKind? {
    switch category {
    case .decision, .agreement: .decision
    case .proposal, .alternative: .proposal
    case .openQuestion, .disagreement: .openQuestion
    case .issue: .issue
    case .risk: .risk
    case .constraint, .dependency: .constraint
    case .rejectedOption: .proposal
    case .keyFact, .number, .date, .overview, .background, .purpose, .rationale, .entity: .fact
    // Actions, owners and due dates belong to tasks; duplicating them here
    // would create a second task list.
    case .action, .owner, .due: nil
    }
  }

  private static func status(for status: SummaryKnowledge.Status) -> KnowledgeStatus? {
    switch status {
    case .confirmed: .active
    case .proposed: .proposed
    case .pending: .unresolved
    case .uncertain: .disputed
    case .notMentioned, .notApplicable: nil
    }
  }

  private static func subjectText(_ text: String) -> String {
    let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
    return String(cleaned.prefix(120))
  }
}

extension Meeting {
  /// The text extraction may quote as evidence. It covers the summary, the
  /// lists and every spoken line, never the title alone.
  var searchableKnowledgeText: String {
    ([summary, notes] + decisions + openQuestions + keyPoints + transcript.map(\.text))
      .joined(separator: "\n")
  }
}
