import Foundation

/// The kind of source the extractor is reading, kept free of the app model so
/// the rules can be checked on the host. Only an internal document or the
/// person's own note may contribute a project decision; a web article or a
/// video contributes reference knowledge, never a decision the project made.
enum ProjectSourceKnowledgeKind: String, Sendable, CaseIterable {
  case youtube, web, image, pdf, document, audio, note, video

  var allowsProjectClaims: Bool {
    switch self {
    case .pdf, .document, .note: true
    case .youtube, .web, .image, .audio, .video: false
    }
  }
}

/// The part of a `ProjectSource` extraction reads: its extracted passages, the
/// structured knowledge its summary produced, and the revision those belong to.
struct ProjectSourceKnowledgeInput: Sendable {
  struct Lists: Sendable {
    var decisions: [String]
    var openQuestions: [String]
    var keyPoints: [String]
  }

  var sourceID: UUID
  var kind: ProjectSourceKnowledgeKind
  var title: String
  var createdAt: Date
  var pageCount: Int?
  var revision: String
  var fingerprint: String?
  var blocks: [ProjectSourceText]
  var knowledge: SummaryKnowledge?
  /// For a note, the person's own explicit lists. A summary is not required.
  var lists: Lists?
}

/// Deterministic knowledge extraction for imported sources. It reads only what
/// the source already holds: the structured facts of its summary and the exact
/// passages those facts cite, or the explicit lists a person wrote in a note.
/// It never calls a model, and a fact whose citation does not resolve to a real
/// passage is dropped.
enum ProjectSourceKnowledgeExtractor {
  static let maximumCandidates = 120

  static func candidates(for input: ProjectSourceKnowledgeInput) -> [KnowledgeCandidate] {
    var candidates: [KnowledgeCandidate] = []
    var seen: Set<String> = []
    var passageByID: [UUID: Int] = [:]
    for index in input.blocks.indices {
      passageByID[SummarySourceSegmentID.make(sourceID: input.sourceID, index: index)] = index
    }

    func add(_ candidate: KnowledgeCandidate) {
      guard candidates.count < maximumCandidates else { return }
      let key = candidate.subjectKey + "\u{1F}" + candidate.normalizedValue + "\u{1F}" + candidate.kind.rawValue
      guard seen.insert(key).inserted else { return }
      candidates.append(candidate)
    }

    func sourceKey(_ kind: KnowledgeKind, _ value: String) -> String {
      "source:" + input.sourceID.uuidString + ":" + kind.rawValue + ":"
        + KnowledgeSubjectKey.normalized(value)
    }

    func evidence(at index: Int, quote: String) -> KnowledgeEvidence? {
      guard input.blocks.indices.contains(index) else { return nil }
      let block = input.blocks[index]
      guard KnowledgeEvidenceRule.excerptOccurs(quote, in: block.text) else { return nil }
      return KnowledgeEvidence(
        sourceType: .source,
        sourceID: input.sourceID,
        page: block.page,
        excerpt: String(quote.prefix(1_000)),
        sourceFingerprint: input.fingerprint,
        sourceRevision: input.revision,
        recordedAt: input.createdAt,
        extractionVersion: KnowledgeLayer.extractionVersion)
    }

    // A summary's facts. A decision-like category is kept only for an internal
    // document or a note; a web page or video cannot state the project's
    // decision on the project's behalf.
    if let knowledge = input.knowledge {
      var topics: [String: String] = [:]
      for topic in knowledge.topics { topics[topic.id] = topic.title }
      for fact in knowledge.facts {
        guard let kind = SummaryKnowledgeMapping.kind(for: fact.category),
              let status = SummaryKnowledgeMapping.status(for: fact.status) else { continue }
        if !input.kind.allowsProjectClaims, Self.isProjectClaim(kind) { continue }
        let value = fact.content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.count >= 4, value.count <= KnowledgeItem.maximumValueLength else { continue }
        var rows: [KnowledgeEvidence] = []
        for reference in fact.sourceReferences ?? [] {
          guard rows.count < 8,
                let id = UUID(uuidString: reference.sourceSegmentID),
                let index = passageByID[id],
                let row = evidence(at: index, quote: reference.quote) else { continue }
          rows.append(row)
        }
        guard !rows.isEmpty else { continue }
        let topic = fact.relatedTopicID.flatMap { topics[$0] }
        let subject = topic ?? String(value.prefix(120))
        let key = topic == nil
          ? sourceKey(kind, value)
          : SummaryKnowledgeMapping.subjectKey(kind: kind, topic: topic, value: value)
        add(KnowledgeCandidate(
          kind: kind,
          subjectKey: key,
          subject: subject,
          value: value,
          status: status,
          origin: .sourceExtraction,
          effectiveAt: input.createdAt,
          evidence: rows))
      }
    }

    // A note's explicit lists. The person wrote the line, so it is quoted from
    // the note itself rather than from a summary about it.
    if let lists = input.lists {
      func passage(for line: String) -> Int? {
        let needle = KnowledgeEvidenceRule.normalized(line)
        guard needle.count >= 4 else { return nil }
        return input.blocks.firstIndex { block in
          KnowledgeEvidenceRule.normalized(block.text).localizedStandardContains(needle)
        }
      }
      func addLine(_ kind: KnowledgeKind, _ status: KnowledgeStatus, _ line: String) {
        let cleaned = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count >= 4, cleaned.count <= KnowledgeItem.maximumValueLength,
              let index = passage(for: cleaned),
              let row = evidence(at: index, quote: cleaned) else { return }
        add(KnowledgeCandidate(
          kind: kind,
          subjectKey: sourceKey(kind, cleaned),
          subject: String(cleaned.prefix(120)),
          value: cleaned,
          status: status,
          origin: .sourceExtraction,
          effectiveAt: input.createdAt,
          evidence: [row]))
      }
      for line in lists.decisions { addLine(.decision, .active, line) }
      for line in lists.openQuestions { addLine(.openQuestion, .unresolved, line) }
      for line in lists.keyPoints { addLine(.fact, .active, line) }
    }
    return candidates
  }

  private static func isProjectClaim(_ kind: KnowledgeKind) -> Bool {
    switch kind {
    case .decision, .openQuestion, .commitment, .proposal: true
    case .fact, .risk, .requirement, .constraint, .issue: false
    }
  }
}
