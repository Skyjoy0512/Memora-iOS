import Foundation

/// The screen fixture compiles the knowledge producer only. These minimal
/// shapes satisfy the revision helpers that also know about documents and
/// imported sources; the fixture never reads or writes either.
struct ProjectSource {
  var id: UUID
  var kind: Kind = .pdf
  var contentFingerprint: String?
  var extractedTextReference: String?
  var pageCount: Int?

  enum Kind: String { case pdf }
}

struct MemoraDocument {
  var id: UUID
  var title: String = ""
  var markdown: String = ""
  var slides: [DocumentSlide] = []
  var pageRevisions: [DocumentPageRevision]?
}

struct DocumentSlide {
  var id: UUID
  var title: String
  var bullets: [String]
  var notes: String
}

struct DocumentPageRevision {
  var title: String
  var markdown: String
}
