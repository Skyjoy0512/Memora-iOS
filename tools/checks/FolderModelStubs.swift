import Foundation

// Stand-ins for the three item types, with only the fields the production
// reference rule and `LibraryMembership` read. The rule itself is the real code.
enum LibraryVisibility: String {
  case visible
  case projectOnly
}

private func needsLibraryVisibility(_ visibility: LibraryVisibility?) -> Bool {
  visibility == .projectOnly
}

struct Meeting: Equatable {
  var id = UUID()
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var updatedAt: Date?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
}

struct MemoraDocument: Equatable {
  var id = UUID()
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var updatedAt: Date?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
}

struct ProjectSource: Equatable {
  var id = UUID()
  var projectID: UUID?
  var additionalProjectIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var updatedAt: Date?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
  var referencesAnyProject: Bool { projectID != nil || additionalProjectIDs?.isEmpty == false }
  func referencesProject(_ id: UUID) -> Bool {
    projectID == id || additionalProjectIDs?.contains(id) == true
  }
}

struct MemoraSpace: Equatable {
  var id = UUID()
}
