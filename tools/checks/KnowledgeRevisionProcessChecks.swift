import Foundation

/// A revision must mean the same thing in a later process. The knowledge JSON
/// used to be encoded without sorted keys, so the same record produced a
/// different revision after a launch and a stored job looked stale. This check
/// is run twice by the script; both runs must print the same two lines.
@main
struct KnowledgeRevisionProcessChecks {
  static func main() {
    let meetingID = UUID(uuidString: "A8E53000-0000-4000-8000-000000000001")!
    let sourceID = UUID(uuidString: "A8E53000-0000-4000-8000-000000000002")!
    let segmentID = SummarySourceSegmentID.make(sourceID: meetingID, index: 0)
    let knowledge = SummaryKnowledge(
      topics: [.init(id: "t1", title: "リリース日")],
      facts: [.init(
        id: "f1", category: .decision, content: "リリース日は1月10日",
        status: .confirmed, relatedTopicID: "t1", relatedFactIDs: nil,
        sourceReferences: [.init(sourceSegmentID: segmentID.uuidString,
                                 quote: "リリース日は1月10日です。", page: nil)],
        speakerIDs: nil, temporalContext: nil, origin: .generated)])
    let activeID = UUID(uuidString: "A8E53000-0000-4000-8000-000000000003")!
    let meeting = Meeting(
      id: meetingID, createdAt: Date(timeIntervalSince1970: 1_800_000_000),
      duration: 60, summary: "リリース日は1月10日", notes: "",
      decisions: ["リリース日は1月10日"], openQuestions: [], keyPoints: [],
      transcript: [TranscriptSegment(id: segmentID, speaker: "田中", speakerID: nil,
                                     timestamp: 0, endTime: 10,
                                     text: "リリース日は1月10日です。")],
      participantIDs: nil,
      summaryVersions: [TemplateSummary(id: activeID, knowledge: knowledge)],
      activeSummaryVersionID: activeID)
    var source = ProjectSource(id: sourceID, kind: .pdf, title: "計画")
    source.extractedTextReference = "text.json"
    source.contentFingerprint = "fingerprint"
    source.pageCount = 1
    source.summary = "リリース日は1月10日"
    source.summaryKnowledge = knowledge
    print(KnowledgeSourceRevision.meeting(meeting))
    print(KnowledgeSourceRevision.source(source))
  }
}
