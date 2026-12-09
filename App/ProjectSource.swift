import Foundation

/// Only newly imported sources live here; existing recordings and documents
/// remain in their original stores and are projected into workspace rows.
struct ProjectSource: Identifiable, Hashable, Codable, Sendable {
  var id = UUID()
  /// The physical/source project that owns this record. Older sources use only
  /// this field, so it stays the canonical owner.
  var projectID: UUID?
  /// Set when the source was captured inside a project. The ordinary Library
  /// list leaves such a source to its project, while search and the project's
  /// AI still reach it. Missing on older sources means visible.
  var libraryVisibility: LibraryVisibility? = nil
  /// Additional projects that reference the same local source. Kept separately
  /// ordered from the canonical owner and omitted when empty.
  var additionalProjectIDs: [UUID]?
  var kind: Kind
  var title: String
  var originalURL: URL?
  var localFileReference: String?
  var thumbnailReference: String?
  var extractedTextReference: String?
  var captionFileReference: String?
  var contentFingerprint: String?
  var createdAt = Date.now
  var updatedAt = Date.now
  var processingStatus = ProcessingStatus.pending
  // Optional so older sources remain readable without claiming full extraction.
  var textCoverage: TextCoverage?
  var privacy = RecordPrivacy()
  var errorInformation: String?
  var metadata: [String: String]?
  var acquiredAt: Date?
  var pageCount: Int?
  var unreadablePages: [Int]?
  var omittedPages: [Int]?
  var ocrPages: [Int]?
  var ocrFailedPages: [Int]?
  var resumePage: Int?
  var summary: String?
  var summaryStatus: ProcessingStatus?
  var summaryTextReference: String?
  /// The `SummaryMode` raw value recorded with a successfully stored summary.
  ///
  /// Optional so sources saved before modes were recorded still decode, with
  /// no mode claimed for their existing summary.
  var summaryModeID: String?
  var summaryAttemptTextReference: String?
  var summaryUpdatedAt: Date?
  var summaryError: String?
  var summaryHistory: [String]?
  var summaryKnowledge: SummaryKnowledge?
  var summaryOptions: SourceSummaryOptions?
  var revisions: [Revision]?
  /// Sources a note was composed with, in the order they were added. The
  /// attachments stay independent records; this is a link, never ownership.
  var attachedSourceIDs: [UUID]?

  enum Kind: String, Codable, Sendable {
    case youtube, web, image, pdf, document, audio, note, video
  }

  enum ProcessingStatus: String, Codable, Sendable {
    case pending, processing, ready, unavailable, failed
  }

  enum TextCoverage: String, Codable, Sendable {
    case complete, partial
  }

  var fileReferences: [String] {
    [localFileReference, thumbnailReference, extractedTextReference, captionFileReference].compactMap { $0 }
      + (revisions ?? []).flatMap { [$0.originalFileReference, $0.textReference].compactMap { $0 } }
  }

  var canProvideText: Bool {
    processingStatus == .ready && extractedTextReference != nil
  }

  /// Whether this physical source belongs to a project through either its
  /// canonical owner or an additional local reference.
  func referencesProject(_ id: UUID) -> Bool {
    projectID == id || additionalProjectIDs?.contains(id) == true
  }

  /// Whether any project, canonical or linked, holds this source.
  var referencesAnyProject: Bool {
    projectID != nil || additionalProjectIDs?.isEmpty == false
  }

  /// Removes only this project's reference. Clearing the canonical owner never
  /// promotes a linked project, and no file or record is deleted.
  mutating func removeProjectReference(_ id: UUID) {
    if projectID == id { projectID = nil }
    guard var ids = additionalProjectIDs else { return }
    ids.removeAll { $0 == id }
    additionalProjectIDs = ids.isEmpty ? nil : ids
  }

  // A summary finishing does not change the original passages sent to Ask AI.
  // Moves, privacy edits and replacement originals must still revoke the read.
  func hasSameReadableEvidence(as other: Self) -> Bool {
    id == other.id && projectID == other.projectID &&
      (additionalProjectIDs ?? []) == (other.additionalProjectIDs ?? []) &&
      kind == other.kind && title == other.title &&
      originalURL == other.originalURL && localFileReference == other.localFileReference &&
      extractedTextReference == other.extractedTextReference && contentFingerprint == other.contentFingerprint &&
      processingStatus == other.processingStatus && textCoverage == other.textCoverage && privacy == other.privacy &&
      errorInformation == other.errorInformation
  }

  mutating func retainRevision() {
    guard let extractedTextReference, revisions?.last?.textReference != extractedTextReference else { return }
    revisions = Array(((revisions ?? []) + [Revision(acquiredAt: acquiredAt ?? updatedAt,
      originalFileReference: localFileReference, textReference: extractedTextReference,
      fingerprint: contentFingerprint, summary: summary)]).suffix(3))
  }

  struct Revision: Codable, Hashable, Sendable {
    var acquiredAt: Date
    var originalFileReference: String?
    var textReference: String
    var fingerprint: String?
    var summary: String?
  }

  /// Removes a deleted source's link from every note, without removing a note
  /// or any other source. Used inside the same delete write.
  static func pruningAttachmentLink(_ id: UUID, in sources: [ProjectSource]) -> [ProjectSource] {
    sources.map { source in
      guard source.attachedSourceIDs?.contains(id) == true else { return source }
      var updated = source
      var ids = updated.attachedSourceIDs ?? []
      ids.removeAll { $0 == id }
      updated.attachedSourceIDs = ids.isEmpty ? nil : ids
      updated.updatedAt = .now
      return updated
    }
  }
}

extension ProjectSource {
  /// True for a source captured inside a project.
  var isProjectOnlyInLibrary: Bool { LibraryVisibility.restored(from: libraryVisibility) == .projectOnly }
}
