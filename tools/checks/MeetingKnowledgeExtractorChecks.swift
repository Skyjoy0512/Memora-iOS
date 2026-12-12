import Foundation

/// Extraction reads what the summary already established, binds it to a real
/// segment, and skips a line it cannot quote. It never invents a decision or an
/// open question that the record does not contain.
@main
struct MeetingKnowledgeExtractorChecks {
  static func main() {
    let segmentID = UUID()
    let segment = TranscriptSegment(
      id: segmentID, speaker: "田中", speakerID: "person-1", timestamp: 10, endTime: 20,
      text: "予算は500万円で承認し、次回までにAPI仕様を確認する。")
    let meeting = Meeting(
      id: UUID(), createdAt: Date(timeIntervalSince1970: 1_800_000_000), duration: 60,
      summary: "予算を確認した。", notes: "",
      decisions: ["予算は500万円で承認"], openQuestions: ["次回までにAPI仕様を確認する"],
      keyPoints: ["リリースは来月"],
      transcript: [segment], participantIDs: [UUID()])
    let candidates = MeetingKnowledgeExtractor.candidates(for: meeting, revision: "r1")
    precondition(candidates.count == 3, "unexpected candidates: \(candidates.map(\.kind.rawValue))")
    let decision = candidates.first { $0.kind == .decision }
    precondition(decision?.value == "予算は500万円で承認")
    precondition(decision?.evidence.count == 1)
    precondition(decision?.evidence[0].sourceRevision == "r1")
    let question = candidates.first { $0.kind == .openQuestion }
    precondition(question?.status == .unresolved)
    let fact = candidates.first { $0.kind == .fact }
    precondition(fact?.value == "リリースは来月")

    // A fact from summary knowledge binds to its segment and keeps the topic as
    // its subject, so a later meeting can compare the same budget.
    let knowledgeID = UUID()
    var knowledge = SummaryKnowledge()
    knowledge.topics = [.init(id: "topic-budget", title: "予算")]
    knowledge.facts = [.init(
      id: "f1", category: .decision, content: "予算は800万円",
      status: .confirmed, relatedTopicID: "topic-budget",
      sourceReferences: [.init(sourceSegmentID: segmentID.uuidString,
                               quote: "予算は500万円で承認", page: nil)])]
    var withKnowledge = meeting
    withKnowledge.summaryVersions = [TemplateSummary(id: knowledgeID, knowledge: knowledge)]
    withKnowledge.activeSummaryVersionID = knowledgeID
    let enriched = MeetingKnowledgeExtractor.candidates(for: withKnowledge, revision: "r2")
    let budget = enriched.first { $0.value == "予算は800万円" }
    precondition(budget?.subjectKey == "topic:予算:decision")
    precondition(budget?.evidence.first?.transcriptSegmentID == segmentID)
    precondition(budget?.evidence.first?.audioStartTime == 10)
    precondition(budget?.evidence.first?.audioEndTime == 20)

    // A quote that is not in the cited segment (and content not in the record)
    // produces no candidate.
    var lying = withKnowledge
    lying.summaryVersions = [TemplateSummary(id: knowledgeID, knowledge: SummaryKnowledge(
      topics: [.init(id: "topic-budget", title: "予算")],
      facts: [.init(id: "f2", category: .decision, content: "予算は900万円",
                    status: .confirmed, relatedTopicID: "topic-budget",
                    sourceReferences: [.init(sourceSegmentID: segmentID.uuidString,
                                             quote: "予算は900万円で承認", page: nil)])]))]
    let rejected = MeetingKnowledgeExtractor.candidates(for: lying, revision: "r3")
    precondition(!rejected.contains { $0.value == "予算は900万円" }, "an unsupported fact was kept")

    // An action belongs to tasks, not to a second knowledge list.
    var actions = withKnowledge
    actions.summaryVersions = [TemplateSummary(id: knowledgeID, knowledge: SummaryKnowledge(
      topics: [], facts: [.init(id: "f3", category: .action, content: "見積もりを送る",
                                status: .confirmed, sourceReferences: [])]))]
    let actionCandidates = MeetingKnowledgeExtractor.candidates(for: actions, revision: "r4")
    precondition(!actionCandidates.contains { $0.value == "見積もりを送る" })

    // Nothing is invented for an empty record.
    let empty = Meeting(id: UUID(), createdAt: .now, duration: 0, summary: "", notes: "",
                        decisions: [], openQuestions: [], keyPoints: [], transcript: [],
                        participantIDs: nil)
    precondition(MeetingKnowledgeExtractor.candidates(for: empty, revision: "r0").isEmpty)

    precondition(MeetingKnowledgeExtractor.cleanedSummaryItems(
      ["**初回の設定を録音後へ移す** ／ **理由：設定が多い**"]) == ["初回の設定を録音後へ移す"])

    // A summary-only record uses lists parsed from the document, not an empty
    // structured array.
    var parsedOnly = empty
    parsedOnly.summary = "予算は500万円で承認"
    parsedOnly.decisions = []
    let parsedCandidates = MeetingKnowledgeExtractor.candidates(
      for: parsedOnly, revision: "r7",
      lists: .init(decisions: ["予算は500万円で承認"], openQuestions: [], keyPoints: []))
    precondition(parsedCandidates.count == 1 && parsedCandidates[0].kind == KnowledgeKind.decision)

    // Repeated lines produce one candidate.
    var repeated = meeting
    repeated.decisions = ["予算は500万円で承認", "予算は500万円で承認"]
    let deduped = MeetingKnowledgeExtractor.candidates(for: repeated, revision: "r5")
    precondition(deduped.filter { $0.value == "予算は500万円で承認" }.count == 1)

    // Title text alone is not evidence.
    var titleOnly = empty
    titleOnly.summary = "予算は500万円で承認"
    titleOnly.decisions = []
    precondition(MeetingKnowledgeExtractor.candidates(for: titleOnly, revision: "r6").isEmpty)

    print("MeetingKnowledgeExtractorChecks: passed (decisions/questions/facts, segment-bound quotes, topic subject, unsupported facts refused, tasks not duplicated, empty record, dedupe)")
  }
}
