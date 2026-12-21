import Foundation

/// A lightweight reference to a Library row used while matching and sorting
/// away from the main actor. It keeps only the identity and ordering fields;
/// the row's text stays in the shared search snapshot instead of being copied
/// into the result list per candidate.
struct LibraryEntryRef: Hashable, Sendable {
  enum Kind: UInt8, Hashable, Sendable {
    case meeting
    case source
    case document

    var prefix: String {
      switch self {
      case .meeting: "meeting"
      case .source: "source"
      case .document: "document"
      }
    }
  }

  var kind: Kind
  var id: UUID
  var date: Date
  /// Matches `LibraryEntry.id` so equal-date rows keep the exact same order.
  var sortID: String

  init(kind: Kind, id: UUID, date: Date) {
    self.kind = kind
    self.id = id
    self.date = date
    self.sortID = "\(kind.prefix)-\(id)"
  }

  static func newestFirst(_ first: LibraryEntryRef, _ second: LibraryEntryRef) -> Bool {
    if first.date != second.date { return first.date > second.date }
    return first.sortID < second.sortID
  }
}
