import Foundation

/// Builds one imported PDF source with a real summary fact set and a pending
/// extraction job, so the simulator can verify the source pipeline end to end:
/// launch resumes the job, reads the passages, validates the quotes and stores
/// knowledge. It is fixture data for the simulator only.
@main
struct SourcePipelineFixture {
  static func main() throws {
    guard CommandLine.arguments.count == 3 else {
      print("usage: fixture <workspace-files-directory> <output-directory>")
      exit(2)
    }
    let filesDirectory = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let output = URL(fileURLWithPath: CommandLine.arguments[2], isDirectory: true)
    try FileManager.default.createDirectory(at: filesDirectory, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

    let folderID = UUID(uuidString: "A8E52000-0000-4000-8000-000000000001")!
    let sourceID = UUID(uuidString: "A8E52000-0000-4000-8000-000000000011")!
    let textReference = "verification-source-text.json"
    let blocks = [
      ProjectSourceText(text: "決定: リリース日は1月10日です。", page: 1),
      ProjectSourceText(text: "予算は500万円で承認しました。", page: 2)
    ]
    try JSONEncoder().encode(blocks).write(
      to: filesDirectory.appendingPathComponent(textReference))

    let firstSegment = SummarySourceSegmentID.make(sourceID: sourceID, index: 0)
    let secondSegment = SummarySourceSegmentID.make(sourceID: sourceID, index: 1)
    let knowledge = SummaryKnowledge(
      contentType: .document,
      topics: [.init(id: "t1", title: "リリース日")],
      facts: [
        .init(id: "v1", category: .decision, content: "リリース日は1月10日",
              status: .confirmed, relatedTopicID: "t1", relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: firstSegment.uuidString,
                                       quote: "リリース日は1月10日です。", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "v2", category: .keyFact, content: "予算は500万円で承認",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: secondSegment.uuidString,
                                       quote: "予算は500万円で承認しました。", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated),
        .init(id: "v3", category: .decision, content: "会場は第2会議室に決定",
              status: .confirmed, relatedTopicID: nil, relatedFactIDs: nil,
              sourceReferences: [.init(sourceSegmentID: firstSegment.uuidString,
                                       quote: "会場は第2会議室に決定", page: nil)],
              speakerIDs: nil, temporalContext: nil, origin: .generated)
      ])

    var source = ProjectSource(id: sourceID, projectID: folderID, kind: .pdf, title: "商品企画 計画書（確認用）")
    source.libraryVisibility = .projectOnly
    source.extractedTextReference = textReference
    source.contentFingerprint = "verification-fingerprint"
    source.processingStatus = .ready
    source.textCoverage = .complete
    source.pageCount = 2
    source.summary = "リリース日は1月10日。予算は500万円で承認。"
    source.summaryStatus = .ready
    source.summaryKnowledge = knowledge
    source.summaryUpdatedAt = .now

    let job = KnowledgeExtractionJob(
      sourceType: .source, sourceID: sourceID,
      sourceRevision: KnowledgeSourceRevision.source(source),
      extractionVersion: KnowledgeLayer.extractionVersion,
      requestedAt: .now)

    let encoder = JSONEncoder()
    var documents: [(String, Data)] = []
    documents.append(("memoraProjectSources.v2", try encoder.encode([source])))
    documents.append(("memoraKnowledge.v1.job." + job.key, try encoder.encode(job)))

    struct Entry: Encodable { var key: String; var base64: String }
    let entries = documents.map { Entry(key: $0.0, base64: $0.1.base64EncodedString()) }
    try encoder.encode(entries).write(to: output.appendingPathComponent("manifest.json"))
    print("source fixture: \(documents.count) documents, revision \(job.sourceRevision.prefix(12))")
  }
}
