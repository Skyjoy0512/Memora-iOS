import Foundation

/// One row the Library, a folder and the Home list can all render. Meetings,
/// saved sources and generated pages keep their own models and their own
/// detail screens; this is only the shared reading of them.
enum LibraryEntry: Identifiable {
  case meeting(Meeting)
  case source(ProjectSource)
  case document(MemoraDocument)

  var id: String {
    switch self {
    case .meeting(let value): "meeting-\(value.id)"
    case .source(let value): "source-\(value.id)"
    case .document(let value): "document-\(value.id)"
    }
  }

  var title: String {
    switch self {
    case .meeting(let value): value.datedListTitle
    case .source(let value): value.title
    case .document(let value): value.displayTitle
    }
  }

  var date: Date {
    switch self {
    case .meeting(let value): value.createdAt
    case .source(let value): value.createdAt
    case .document(let value): value.updatedAt
    }
  }

  var icon: MemoraIcon {
    switch self {
    case .meeting(let value): value.source.icon
    case .source(let value): value.icon
    case .document(let value): value.kind == .slides ? .rectangleOnRectangleAngled : .docText
    }
  }

  var kindLabel: String {
    switch self {
    case .meeting: "ノート"
    case .source(let value): value.kindLabel
    case .document(let value): value.kind == .slides ? "スライド" : "成果物"
    }
  }

  var route: LibraryRoute {
    switch self {
    case .meeting(let value): .meeting(value.id)
    case .source(let value): .projectSource(value.id)
    case .document(let value): .document(value.id)
    }
  }

  /// The identity a hero transition uses. It matches the route's identifier,
  /// so a card can grow into the screen it opens.
  var transitionID: AnyHashable {
    switch self {
    case .meeting(let value): AnyHashable(value.id)
    case .source(let value): AnyHashable(value.id)
    case .document(let value): AnyHashable(value.id)
    }
  }

  var folderIDs: [UUID] {
    switch self {
    case .meeting(let value): value.folderIDs
    case .source(let value): value.folderIDs
    case .document(let value): value.folderIDs
    }
  }

  var isFiledInAnyFolder: Bool {
    switch self {
    case .meeting(let value): value.isFiledInAnyFolder
    case .source(let value): value.isFiledInAnyFolder
    case .document(let value): value.isFiledInAnyFolder
    }
  }

  /// A meeting that is still being processed or failed needs the person's
  /// attention; a finished one needs no badge.
  var needsAttention: Bool {
    guard case .meeting(let value) = self else { return false }
    switch value.status {
    case .ready, .partialFailure: return false
    default: return true
    }
  }

  func matches(_ query: String) -> Bool {
    guard !query.isEmpty else { return true }
    switch self {
    case .meeting(let value):
      return CollectionSearch.matches(query, fields: [value.displayTitle, value.datedListTitle, value.dateTitleKey, value.notes])
    case .source(let value):
      return CollectionSearch.matches(query, fields: [value.title, value.summary ?? ""])
    case .document(let value):
      return CollectionSearch.matches(query, fields: [value.displayTitle, value.preview])
    }
  }
}

extension LibraryEntry {
  /// Newest first, with a stable identity for equal dates.
  static func ordered(_ entries: [LibraryEntry]) -> [LibraryEntry] {
    entries.sorted { first, second in
      if first.date != second.date { return first.date > second.date }
      return first.id < second.id
    }
  }
}
