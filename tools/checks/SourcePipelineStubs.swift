import Foundation

// The fixture encodes a source and a pending extraction job; it never reads a
// document. These minimal types satisfy the revision helpers.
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

enum SummaryEngineChoice: String, Codable, Sendable {
  case automatic
}
