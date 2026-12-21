import Foundation

struct ProjectSource {
  enum Kind: String, Codable, Hashable { case note, web }
  enum ProcessingStatus: String, Codable, Hashable { case pending, ready }
  enum TextCoverage: String, Codable, Hashable { case complete, partial }

  var id = UUID()
  var projectID: UUID?
  var additionalProjectIDs: [UUID]?
  var kind = Kind.note
  var title = ""
  var originalURL: URL?
  var localFileReference: String?
  var extractedTextReference: String?
  var contentFingerprint: String?
  var processingStatus = ProcessingStatus.ready
  var textCoverage: TextCoverage? = .complete
  var summary: String?
  var privacy = RecordPrivacy()
  var errorInformation: String?
}

struct RecordPrivacy: Hashable {
  var allowsCloudAI = false
  var updatedAt = Date(timeIntervalSince1970: 0)
}

@main
struct SearchRequestChecks {
  static func main() {
    let generation = UUID()
    let project = UUID()
    let sources = (0..<50).map { index in
      ProjectSource(projectID: project, kind: .note, title: "資料 \(index)",
        originalURL: URL(string: "https://example.com/\(index)"),
        extractedTextReference: "ref-\(index)", contentFingerprint: "fp-\(index)",
        summary: "概要 \(index)")
    }

    // A blank query returns before touching the source fingerprint.
    let blank = SourceSearchRequest.make(query: " \n\t", sources: sources, workspaceGeneration: generation)
    precondition(!blank.hasQuery && !blank.hasSources)
    precondition(blank.sourceFingerprint == 0 && blank.sourceCount == 0)

    let request = SourceSearchRequest.make(query: "予算", sources: sources, workspaceGeneration: generation)
    precondition(request.hasQuery && request.hasSources && request.sourceCount == sources.count)
    precondition(request.sourceFingerprint != 0)
    precondition(request == SourceSearchRequest.make(query: "予算", sources: sources, workspaceGeneration: generation))

    var edited = sources
    edited[7].privacy.updatedAt = Date(timeIntervalSince1970: 5)
    precondition(SourceSearchRequest.make(query: "予算", sources: edited, workspaceGeneration: generation).sourceFingerprint
      != request.sourceFingerprint, "a privacy revision change must invalidate the request")
    var deleted = sources
    deleted.remove(at: 3)
    precondition(SourceSearchRequest.make(query: "予算", sources: deleted, workspaceGeneration: generation).sourceFingerprint
      != request.sourceFingerprint, "a deleted source must invalidate the request")
    var extracted = sources
    extracted[2].extractedTextReference = "ref-new"
    extracted[2].contentFingerprint = "fp-new"
    precondition(SourceSearchRequest.make(query: "予算", sources: extracted, workspaceGeneration: generation).sourceFingerprint
      != request.sourceFingerprint, "an extraction completion must invalidate the request")
    var linked = sources
    linked[1].additionalProjectIDs = [UUID()]
    precondition(SourceSearchRequest.make(query: "予算", sources: linked, workspaceGeneration: generation).sourceFingerprint
      != request.sourceFingerprint, "an added project reference must invalidate the request")

    let otherWorkspace = SourceSearchRequest.make(query: "予算", sources: sources, workspaceGeneration: UUID())
    precondition(otherWorkspace != request)
    let protected = SourceSearchRequest.make(query: "予算", sources: sources, workspaceGeneration: generation,
      currentTeamID: nil, isStoreProtected: true, isRestoring: false)
    precondition(protected != request)
    let restoring = SourceSearchRequest.make(query: "予算", sources: sources, workspaceGeneration: generation,
      currentTeamID: nil, isStoreProtected: false, isRestoring: true)
    precondition(restoring != request)
    print("SearchRequestChecks: passed (blank query exits before fingerprinting; fingerprint changes on privacy, delete, extraction and project-link edits; workspace/protection/restore identity; host fixture)")
  }
}
