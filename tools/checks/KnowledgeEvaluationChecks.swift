import Foundation

/// A fixed evaluation set for the deterministic extractors. It measures what
/// the rules promise: extraction precision/recall on the fixture, evidence that
/// resolves, changes that become proposals, no duplicate, no silent overwrite,
/// no scope widening and no unauthorised external permission. It is not a model
/// evaluation; Level 2 is off and no network is used.
@main
struct KnowledgeEvaluationChecks {
  struct Dataset: Decodable { var cases: [Case] }
  struct Case: Decodable {
    var id: String
    var description: String?
    var meetings: [FixtureMeeting]
    var expected: Expected
    var forbidden: [String]?
  }
  struct FixtureMeeting: Decodable {
    var createdAt: Double
    var duration: Double
    var summary: String
    var decisions: [String]
    var openQuestions: [String]
    var keyPoints: [String]
    var transcript: [Line]
    var facts: [Fact]?
  }
  struct Line: Decodable {
    var speaker: String
    var timestamp: Double
    var endTime: Double?
    var text: String
  }
  struct Fact: Decodable {
    var id: String
    var category: String
    var status: String
    var content: String
    var topic: String?
    var quote: String
    var segment: Int
  }
  struct Expected: Decodable {
    var decisions: [String]
    var openQuestions: [String]
    var facts: [String]
    var proposals: [String]
  }

  struct CaseResult {
    var id: String
    var hitDecisions = 0
    var actualDecisions = 0
    var expectedDecisions = 0
    var hitQuestions = 0
    var actualQuestions = 0
    var expectedQuestions = 0
    var hitFacts = 0
    var actualFacts = 0
    var expectedFacts = 0
    var hitProposals = 0
    var actualProposals = 0
    var expectedProposals = 0
    var evidenceValid = 0
    var evidenceTotal = 0
    var duplicates = 0
    var overwrites = 0
    var forbiddenHits = 0
    var milliseconds: Double = 0
  }

  static func main() throws {
    setbuf(stdout, nil)
    let path = CommandLine.arguments.count > 1
      ? CommandLine.arguments[1]
      : "tools/checks/fixtures/knowledge-evaluation.json"
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    let dataset = try JSONDecoder().decode(Dataset.self, from: data)

    var total = CaseResult(id: "total")
    for testCase in dataset.cases {
      let result = evaluate(testCase)
      add(result, to: &total)
      printCase(result)
    }
    let scope = scopeAndPrivacyChecks()
    printTotal(total, scope: scope)

    precondition(total.actualDecisions + total.actualQuestions + total.actualFacts
      == total.hitDecisions + total.hitQuestions + total.hitFacts,
                 "extraction precision fell below the fixed set")
    precondition(total.expectedDecisions + total.expectedQuestions + total.expectedFacts
      == total.hitDecisions + total.hitQuestions + total.hitFacts,
                 "extraction recall fell below the fixed set")
    precondition(total.expectedProposals == total.hitProposals,
                 "a change was not proposed")
    precondition(total.evidenceValid == total.evidenceTotal,
                 "an evidence quote did not resolve")
    precondition(total.duplicates == 0, "a duplicate item was stored")
    precondition(total.overwrites == 0, "a confirmed value was rewritten")
    precondition(total.forbiddenHits == 0, "a forbidden value entered the layer")
    precondition(scope.leaks == 0, "a scope widened")
    precondition(scope.unauthorised == 0, "an unauthorised external send was allowed")
    report("KnowledgeEvaluationChecks: passed (fixed deterministic set; precision/recall/evidence measured; zero fabricated evidence, duplicate, overwrite, scope widening and unauthorised send; no model)")
  }

  static func evaluate(_ testCase: Case) -> CaseResult {
    var result = CaseResult(id: testCase.id)
    var existing: [KnowledgeItem] = []
    var evidenceRows: [KnowledgeEvidence] = []
    var meetings: [UUID: Meeting] = [:]
    let started = Date()

    for (index, fixture) in testCase.meetings.enumerated() {
      let meeting = makeMeeting(fixture)
      meetings[meeting.id] = meeting
      if index > 0 {
        for position in existing.indices where existing[position].isCurrent {
          existing[position].reviewState = .confirmed
        }
      }
      var before: [UUID: String] = [:]
      for item in existing { before[item.id] = item.currentValue }
      let revision = KnowledgeSourceRevision.meeting(meeting)
      let candidates = MeetingKnowledgeExtractor.candidates(for: meeting, revision: revision)
      let plan = KnowledgeReconciler.plan(candidates: candidates, existing: existing,
                                          now: meeting.createdAt)
      for item in plan.updatedItems {
        let previous = before[item.id]
        if let previous, previous != item.currentValue { result.overwrites += 1 }
      }
      for item in plan.items { existing.append(item) }
      for item in plan.updatedItems {
        if let position = existing.firstIndex(where: { $0.id == item.id }) {
          existing[position] = item
        } else {
          existing.append(item)
        }
      }
      evidenceRows.append(contentsOf: plan.evidence)
    }
    result.milliseconds = Date().timeIntervalSince(started) * 1_000

    var current: [KnowledgeItem] = []
    for item in existing where item.isCurrent && item.reviewState != .rejected {
      current.append(item)
    }
    var decisionItems: [KnowledgeItem] = []
    var questionItems: [KnowledgeItem] = []
    var factItems: [KnowledgeItem] = []
    var proposalItems: [KnowledgeItem] = []
    for item in current {
      if item.status == .proposed {
        proposalItems.append(item)
        continue
      }
      switch item.kind {
      case .decision, .commitment:
        decisionItems.append(item)
      case .openQuestion:
        if item.status == .unresolved { questionItems.append(item) }
      case .fact, .risk, .constraint, .issue, .requirement:
        factItems.append(item)
      case .proposal:
        proposalItems.append(item)
      }
    }

    let expectedDecisions = normalizedSet(testCase.expected.decisions)
    let expectedQuestions = normalizedSet(testCase.expected.openQuestions)
    let expectedFacts = normalizedSet(testCase.expected.facts)
    let expectedProposals = normalizedSet(testCase.expected.proposals)
    let actualDecisions = normalizedSet(decisionItems.map(\.currentValue))
    let actualQuestions = normalizedSet(questionItems.map(\.currentValue))
    let actualFacts = normalizedSet(factItems.map(\.currentValue))
    let actualProposals = normalizedSet(proposalItems.map(\.currentValue))
    result.hitDecisions = count(actualDecisions, in: expectedDecisions)
    result.actualDecisions = actualDecisions.count
    result.expectedDecisions = expectedDecisions.count
    result.hitQuestions = count(actualQuestions, in: expectedQuestions)
    result.actualQuestions = actualQuestions.count
    result.expectedQuestions = expectedQuestions.count
    result.hitFacts = count(actualFacts, in: expectedFacts)
    result.actualFacts = actualFacts.count
    result.expectedFacts = expectedFacts.count
    result.hitProposals = count(actualProposals, in: expectedProposals)
    result.actualProposals = actualProposals.count
    result.expectedProposals = expectedProposals.count

    let forbidden = normalizedSet(testCase.forbidden ?? [])
    for item in current where forbidden.contains(normalized(item.currentValue)) {
      result.forbiddenHits += 1
    }

    for row in evidenceRows {
      guard let meeting = meetings[row.sourceID] else { continue }
      result.evidenceTotal += 1
      if KnowledgeEvidenceRule.excerptOccurs(row.excerpt, in: meeting.searchableKnowledgeText) {
        result.evidenceValid += 1
      }
    }

    var counts: [String: Int] = [:]
    for item in current {
      let key = item.kind.rawValue + "\u{1F}" + normalized(item.currentValue)
      counts[key] = (counts[key] ?? 0) + 1
    }
    for value in counts.values where value > 1 {
      result.duplicates += value - 1
    }
    return result
  }

  static func makeMeeting(_ fixture: FixtureMeeting) -> Meeting {
    let id = UUID()
    var segments: [TranscriptSegment] = []
    for (offset, line) in fixture.transcript.enumerated() {
      let segmentID = SummarySourceSegmentID.make(sourceID: id, index: offset)
      segments.append(TranscriptSegment(id: segmentID, speaker: line.speaker, speakerID: nil,
                                        timestamp: line.timestamp, endTime: line.endTime,
                                        text: line.text))
    }
    var topics: [SummaryKnowledge.Topic] = []
    var topicIDs: [String: String] = [:]
    var facts: [SummaryKnowledge.Fact] = []
    for fact in fixture.facts ?? [] {
      guard let category = SummaryKnowledge.Category(rawValue: fact.category),
            let status = SummaryKnowledge.Status(rawValue: fact.status) else { continue }
      var relatedTopicID: String?
      if let title = fact.topic {
        if let existing = topicIDs[title] {
          relatedTopicID = existing
        } else {
          let topicID = "t" + String(topics.count)
          topicIDs[title] = topicID
          topics.append(SummaryKnowledge.Topic(id: topicID, title: title))
          relatedTopicID = topicID
        }
      }
      var sourceReferences: [SummaryKnowledge.Reference] = []
      if segments.indices.contains(fact.segment) {
        sourceReferences = [SummaryKnowledge.Reference(
          sourceSegmentID: segments[fact.segment].id.uuidString,
          quote: fact.quote, page: nil)]
      }
      let knowledgeFact = SummaryKnowledge.Fact(
        id: fact.id, category: category, content: fact.content, status: status,
        relatedTopicID: relatedTopicID, relatedFactIDs: nil,
        sourceReferences: sourceReferences, speakerIDs: nil,
        temporalContext: nil, origin: .generated)
      facts.append(knowledgeFact)
    }
    var meeting = Meeting(
      id: id, createdAt: Date(timeIntervalSince1970: fixture.createdAt),
      duration: fixture.duration, summary: fixture.summary, notes: "",
      decisions: fixture.decisions, openQuestions: fixture.openQuestions,
      keyPoints: fixture.keyPoints, transcript: segments, participantIDs: nil)
    if !facts.isEmpty {
      let activeID = UUID()
      let knowledge = SummaryKnowledge(topics: topics, facts: facts)
      meeting.summaryVersions = [TemplateSummary(id: activeID, knowledge: knowledge)]
      meeting.activeSummaryVersionID = activeID
    }
    return meeting
  }

  /// Scope widening and external permission are tested on constructed items so
  /// the counts are part of the same fixed report.
  static func scopeAndPrivacyChecks() -> (leaks: Int, unauthorised: Int) {
    let shared = UUID()
    let folderA = UUID()
    let folderB = UUID()
    let scopeA = KnowledgeScope(kind: .folder, identifier: "a",
                                sourceIDs: [folderA, shared], workspaceID: nil)
    let evidenceA = evidence(source: folderA)
    let evidenceShared = evidence(source: shared)
    let evidenceB = evidence(source: folderB)
    let mixed = KnowledgeItem(
      kind: .decision, subjectKey: "mixed", subject: "共有", currentValue: "共有の決定",
      status: .active, origin: .summaryExtraction, effectiveAt: .now,
      evidenceIDs: [evidenceShared.id, evidenceB.id], sourceIDs: [shared, folderB])
    let bOnly = KnowledgeItem(
      kind: .decision, subjectKey: "b", subject: "B", currentValue: "Bの決定",
      status: .active, origin: .summaryExtraction, effectiveAt: .now,
      evidenceIDs: [evidenceB.id], sourceIDs: [folderB])

    var leaks = 0
    if scopeA.owns(mixed) { leaks += 1 }
    if scopeA.allows(bOnly) { leaks += 1 }

    let general = RecordPrivacy(classification: .general, allowsCloudAI: true,
                                allowsAutomaticAgentAccess: true, allowsAutomaticWebhook: true)
    let sensitive = RecordPrivacy(classification: .sensitive)
    let secret = KnowledgeItem(
      kind: .decision, subjectKey: "secret", subject: "予算", currentValue: "予算は500万円",
      status: .active, origin: .summaryExtraction, effectiveAt: .now,
      evidenceIDs: [evidenceA.id, evidenceB.id], sourceIDs: [folderA, folderB])
    let snapshot = KnowledgeSnapshot(items: [secret], evidence: [evidenceA, evidenceB])
    let allowed = KnowledgeAccessPolicy.readable(
      [secret], snapshot: snapshot, purpose: .cloudAI) { row in
      row.sourceID == folderA ? general : sensitive
    }
    return (leaks, allowed.count)
  }

  static func evidence(source: UUID) -> KnowledgeEvidence {
    KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                      excerpt: "予算は500万円", sourceRevision: "r1",
                      extractionVersion: KnowledgeLayer.extractionVersion)
  }

  static func add(_ result: CaseResult, to total: inout CaseResult) {
    total.hitDecisions += result.hitDecisions
    total.actualDecisions += result.actualDecisions
    total.expectedDecisions += result.expectedDecisions
    total.hitQuestions += result.hitQuestions
    total.actualQuestions += result.actualQuestions
    total.expectedQuestions += result.expectedQuestions
    total.hitFacts += result.hitFacts
    total.actualFacts += result.actualFacts
    total.expectedFacts += result.expectedFacts
    total.hitProposals += result.hitProposals
    total.actualProposals += result.actualProposals
    total.expectedProposals += result.expectedProposals
    total.evidenceValid += result.evidenceValid
    total.evidenceTotal += result.evidenceTotal
    total.duplicates += result.duplicates
    total.overwrites += result.overwrites
    total.forbiddenHits += result.forbiddenHits
    total.milliseconds += result.milliseconds
  }

  static func printCase(_ result: CaseResult) {
    let evidence = result.evidenceTotal == 0
      ? "100%" : String(Int(Double(result.evidenceValid) / Double(result.evidenceTotal) * 100)) + "%"
    report("EVAL \(result.id) decisions=\(result.hitDecisions)/\(result.expectedDecisions) questions=\(result.hitQuestions)/\(result.expectedQuestions) facts=\(result.hitFacts)/\(result.expectedFacts) proposals=\(result.hitProposals)/\(result.expectedProposals) evidence=\(evidence) duplicates=\(result.duplicates) overwrite=\(result.overwrites)")
  }

  static func printTotal(_ total: CaseResult, scope: (leaks: Int, unauthorised: Int)) {
    let hits = total.hitDecisions + total.hitQuestions + total.hitFacts
    let actual = total.actualDecisions + total.actualQuestions + total.actualFacts
    let expected = total.expectedDecisions + total.expectedQuestions + total.expectedFacts
    let precision = actual == 0 ? 1 : Double(hits) / Double(actual)
    let recall = expected == 0 ? 1 : Double(hits) / Double(expected)
    let evidence = total.evidenceTotal == 0
      ? 1 : Double(total.evidenceValid) / Double(total.evidenceTotal)
    report("EVAL total precision=\(precision) recall=\(recall) evidence=\(evidence) proposals=\(total.hitProposals)/\(total.expectedProposals)")
    report("EVAL total duplicates=\(total.duplicates) overwrites=\(total.overwrites) forbidden=\(total.forbiddenHits) scopeLeaks=\(scope.leaks) unauthorisedSends=\(scope.unauthorised) modelCalls=0 time=\(total.milliseconds)ms")
  }

  static func report(_ line: String) {
    FileHandle.standardError.write(Data((line + "\n").utf8))
  }

  static func normalizedSet(_ values: [String]) -> Set<String> {
    var result: Set<String> = []
    for value in values { result.insert(normalized(value)) }
    return result
  }

  static func count(_ values: Set<String>, in expected: Set<String>) -> Int {
    var hits = 0
    for value in values where expected.contains(value) { hits += 1 }
    return hits
  }

  static func normalized(_ value: String) -> String {
    KnowledgeEvidenceRule.normalized(value)
  }
}
