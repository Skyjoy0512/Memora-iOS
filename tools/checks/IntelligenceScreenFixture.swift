import Foundation

/// Builds a two-occurrence meeting series and runs the real local extractor, so
/// the simulator screens can be checked against stored knowledge instead of a
/// hand-written picture. The output is a JSON manifest of SQLite documents; it
/// is fixture data for the simulator only, never shipped sample content.
@main
struct IntelligenceScreenFixture {
  static func main() throws {
    guard CommandLine.arguments.count == 2 else {
      print("usage: fixture <output-directory>")
      exit(2)
    }
    let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

    let folderID = UUID(uuidString: "A8E51000-0000-4000-8000-000000000001")!
    let olderID = UUID(uuidString: "A8E51000-0000-4000-8000-000000000011")!
    let newerID = UUID(uuidString: "A8E51000-0000-4000-8000-000000000012")!
    let now = Date.now

    let older = meeting(id: olderID, folderID: folderID,
                        createdAt: now.addingTimeInterval(-7 * 24 * 3600),
                        summary: """
                        # 週次定例

                        ## 決定事項
                        - リリース日は12月20日に決定
                        - 予算は500万円で承認

                        ## 未解決
                        - 公開範囲をどうするか
                        """,
                        decisions: ["リリース日は12月20日に決定", "予算は500万円で承認"],
                        questions: ["公開範囲をどうするか"],
                        lines: [
                          "リリース日は12月20日に決定します。",
                          "予算は500万円で承認しました。",
                          "公開範囲をどうするかは次回までに確認します。"
                        ],
                        day: "12月1日")
    let newer = meeting(id: newerID, folderID: folderID,
                        createdAt: now.addingTimeInterval(-1 * 24 * 3600),
                        summary: """
                        # 週次定例

                        ## 決定事項
                        - リリース日は12月20日に決定
                        - 予算は500万円で承認
                        - 会場は第2会議室に決定

                        ## 未解決
                        - 公開範囲をどうするか
                        - 認証方式をどうするか
                        """,
                        decisions: ["リリース日は12月20日に決定", "予算は500万円で承認", "会場は第2会議室に決定"],
                        questions: ["公開範囲をどうするか", "認証方式をどうするか"],
                        lines: [
                          "リリース日は12月20日に決定です。変更ありません。",
                          "予算は500万円で承認しています。",
                          "会場は第2会議室に決定しました。",
                          "公開範囲をどうするかは引き続き確認します。",
                          "認証方式をどうするかを新たに確認します。"
                        ],
                        day: "12月8日")

    var olderMeeting = older
    var newerMeeting = newer
    olderMeeting.calendarSeriesID = "verify-series"
    newerMeeting.calendarSeriesID = "verify-series"

    let olderRevision = KnowledgeSourceRevision.meeting(olderMeeting)
    let olderPlan = KnowledgeReconciler.plan(
      candidates: MeetingKnowledgeExtractor.candidates(for: olderMeeting, revision: olderRevision),
      existing: [], now: olderMeeting.createdAt)
    let existing = olderPlan.items + olderPlan.updatedItems
    let newerRevision = KnowledgeSourceRevision.meeting(newerMeeting)
    let newerPlan = KnowledgeReconciler.plan(
      candidates: MeetingKnowledgeExtractor.candidates(for: newerMeeting, revision: newerRevision),
      existing: existing, now: newerMeeting.createdAt)

    var items = olderPlan.items
    for item in newerPlan.items { items.append(item) }
    for item in newerPlan.updatedItems {
      if let index = items.firstIndex(where: { $0.id == item.id }) {
        items[index] = item
      } else {
        items.append(item)
      }
    }
    var evidence = olderPlan.evidence
    for row in newerPlan.evidence where !evidence.contains(where: { $0.id == row.id }) {
      evidence.append(row)
    }
    var events = olderPlan.events
    for event in newerPlan.events where !events.contains(where: { $0.id == event.id }) {
      events.append(event)
    }
    var relationships = olderPlan.relationships
    for row in newerPlan.relationships where !relationships.contains(where: { $0.id == row.id }) {
      relationships.append(row)
    }

    let encoder = JSONEncoder()
    encoder.dateEncodingStrategy = .deferredToDate
    var documents: [(key: String, data: Data)] = []
    func add(_ key: String, _ value: some Encodable) throws {
      documents.append((key, try encoder.encode(value)))
    }

    let space = MemoraSpace(id: folderID, name: "商品企画（確認用）", symbol: "folder")
    try add("memoraMeetings", [olderMeeting, newerMeeting])
    try add("memoraSpaces", [space])
    try add("memoraKnowledge.v1.generation", 1)
    for item in items { try add(knowledgeKey("item", item.id.uuidString), item) }
    for row in evidence { try add(knowledgeKey("evidence", row.id.uuidString), row) }
    for row in events { try add(knowledgeKey("event", row.id.uuidString), row) }
    for row in relationships { try add(knowledgeKey("relationship", row.id.uuidString), row) }
    for (sourceID, revision) in [(olderMeeting.id, olderRevision), (newerMeeting.id, newerRevision)] {
      var job = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceID,
                                       sourceRevision: revision,
                                       extractionVersion: KnowledgeLayer.extractionVersion)
      _ = job.start(at: olderMeeting.createdAt)
      job.succeed(at: olderMeeting.createdAt)
      try add(knowledgeKey("job", job.key), job)
    }

    struct Entry: Encodable { var key: String; var base64: String }
    let entries = documents.map { Entry(key: $0.key, base64: $0.data.base64EncodedString()) }
    try encoder.encode(entries).write(to: output.appendingPathComponent("manifest.json"))
    print("fixture: \(items.count) items, \(evidence.count) evidence, \(events.count) events")
  }

  static func knowledgeKey(_ row: String, _ id: String) -> String {
    "memoraKnowledge.v1." + row + "." + id
  }

  static func meeting(id: UUID, folderID: UUID, createdAt: Date, summary: String,
                     decisions: [String], questions: [String], lines: [String],
                     day: String) -> Meeting {
    var transcript: [TranscriptSegment] = []
    for (index, line) in lines.enumerated() {
      transcript.append(TranscriptSegment(
        id: UUID(), speaker: index.isMultiple(of: 2) ? "田中" : "佐藤",
        speakerIsCertain: true, timestamp: Double(index) * 12,
        text: line, endTime: Double(index) * 12 + 10))
    }
    var meeting = Meeting(id: id, title: "週次定例（確認用）", createdAt: createdAt,
                          duration: 900, source: .recording, status: .ready,
                          summary: summary, keyPoints: [], decisions: decisions,
                          openQuestions: questions, transcript: transcript,
                          spaceID: folderID)
    meeting.notes = "画面確認用のフィクスチャです（\(day)）。実際の録音ではありません。"
    return meeting
  }
}
