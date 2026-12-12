import Foundation

/// A source must produce knowledge only from passages it can quote. A web page
/// or video may add reference facts, but it may not decide the project's
/// decisions; a note's own explicit lists may.
@main
struct ProjectSourceKnowledgeChecks {
  static func main() {
    let sourceID = UUID()
    let blocks = [
      ProjectSourceText(text: "決定: リリース日は1月10日です。", page: 1),
      ProjectSourceText(text: "予算は500万円で承認しました。", page: 2),
      ProjectSourceText(text: "リスク: 認証基盤の遅延。", page: 3)
    ]
    let ids = blocks.indices.map { SummarySourceSegmentID.make(sourceID: sourceID, index: $0) }
    let knowledge = SummaryKnowledge(
      topics: [.init(id: "t1", title: "リリース日")],
      facts: [
        .init(id: "f1", category: .decision, content: "リリース日は1月10日",
              status: .confirmed, relatedTopicID: "t1", relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: ids[0].uuidString,
                                       quote: "リリース日は1月10日です。", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "f2", category: .decision, content: "会場は第2会議室",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: ids[0].uuidString,
                                       quote: "会場は第2会議室", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "f3", category: .keyFact, content: "予算は500万円で承認",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: ids[1].uuidString,
                                       quote: "予算は500万円で承認しました。", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "f4", category: .risk, content: "認証基盤の遅延",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: ids[2].uuidString,
                                       quote: "認証基盤の遅延", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "f5", category: .openQuestion, content: "公開範囲をどうするか",
              status: .pending, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: ids[1].uuidString,
                                       quote: "公開範囲", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "f6", category: .decision, content: "根拠のない決定",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: nil, speakerIDs: nil, temporalContext: nil, origin: .generated)
      ])

    let pdf = ProjectSourceKnowledgeExtractor.candidates(for: .init(
      sourceID: sourceID, kind: .pdf, title: "計画", createdAt: date,
      pageCount: 3, revision: "r1", fingerprint: "fp",
      blocks: blocks, knowledge: knowledge, lists: nil))
    precondition(pdf.count == 3, "a PDF should keep decisions, facts and risks")
    let decision = pdf.first { $0.kind == .decision }
    precondition(decision?.value == "リリース日は1月10日")
    precondition(decision?.subjectKey == "topic:" + KnowledgeSubjectKey.normalized("リリース日") + ":decision")
    precondition(decision?.evidence.first?.page == 1)
    precondition(decision?.evidence.first?.sourceType == .source)
    precondition(decision?.evidence.first?.sourceRevision == "r1")
    precondition(decision?.origin == .sourceExtraction)
    precondition(!pdf.contains { $0.value == "会場は第2会議室" },
                 "a quote that is not in the passage was accepted")
    precondition(!pdf.contains { $0.value == "公開範囲をどうするか" },
                 "a short quote was accepted")
    precondition(!pdf.contains { $0.value == "根拠のない決定" },
                 "a fact without a reference became evidence")
    precondition(pdf.first { $0.kind == .fact }?.evidence.first?.page == 2)
    precondition(pdf.first { $0.kind == .risk }?.evidence.first?.page == 3)

    // A web article contributes facts but cannot decide the project's work.
    let web = ProjectSourceKnowledgeExtractor.candidates(for: .init(
      sourceID: sourceID, kind: .web, title: "記事", createdAt: date,
      pageCount: nil, revision: "r1", fingerprint: "fp",
      blocks: blocks, knowledge: knowledge, lists: nil))
    precondition(!web.contains { $0.kind == .decision || $0.kind == .openQuestion },
                 "a web article stated a project decision")
    precondition(web.contains { $0.kind == .fact })
    precondition(web.contains { $0.kind == .risk })
    precondition(web.first { $0.kind == .fact }?.subjectKey.hasPrefix("source:") == true,
                 "a web fact took a project topic identity")

    // A note's explicit lists are the person's own words.
    let noteBlocks = [
      ProjectSourceText(text: "## 決定事項\n- 会場は第2会議室に決定", page: nil),
      ProjectSourceText(text: "## 未解決\n- 公開範囲をどうするか", page: nil)
    ]
    let note = ProjectSourceKnowledgeExtractor.candidates(for: .init(
      sourceID: sourceID, kind: .note, title: "メモ", createdAt: date,
      pageCount: nil, revision: "r2", fingerprint: nil, blocks: noteBlocks,
      knowledge: nil,
      lists: .init(decisions: ["会場は第2会議室に決定", "存在しない行"],
                   openQuestions: ["公開範囲をどうするか"], keyPoints: [])))
    precondition(note.count == 2)
    precondition(note.contains { $0.kind == .decision && $0.value == "会場は第2会議室に決定" })
    precondition(note.contains { $0.kind == .openQuestion && $0.status == .unresolved })
    precondition(!note.contains { $0.value == "存在しない行" })
    precondition(note.allSatisfy { $0.evidence.allSatisfy { $0.excerpt.count >= 4 } })

    // The same claim twice is stored once.
    let duplicate = ProjectSourceKnowledgeExtractor.candidates(for: .init(
      sourceID: sourceID, kind: .pdf, title: "計画", createdAt: date,
      pageCount: 3, revision: "r1", fingerprint: "fp", blocks: blocks,
      knowledge: SummaryKnowledge(topics: [], facts: [knowledge.facts[0], knowledge.facts[0]]),
      lists: nil))
    precondition(duplicate.count == 1)

    // No passages means nothing to quote, even when a summary exists.
    let empty = ProjectSourceKnowledgeExtractor.candidates(for: .init(
      sourceID: sourceID, kind: .pdf, title: "計画", createdAt: date,
      pageCount: nil, revision: "r1", fingerprint: "fp", blocks: [],
      knowledge: knowledge, lists: nil))
    precondition(empty.isEmpty)
    print("ProjectSourceKnowledgeChecks: passed (passages quoted, page kept, external sources cannot decide, notes use their own lists, duplicates and missing references refused)")
  }

  static let date = Date(timeIntervalSince1970: 1_800_000_000)
}
