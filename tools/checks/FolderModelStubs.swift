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

struct Meeting {
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
}

struct MemoraDocument {
  var spaceID: UUID?
  var additionalSpaceIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
}

struct ProjectSource {
  var projectID: UUID?
  var additionalProjectIDs: [UUID]?
  var libraryVisibility: LibraryVisibility?
  var isProjectOnlyInLibrary: Bool { needsLibraryVisibility(libraryVisibility) }
  var referencesAnyProject: Bool { projectID != nil || additionalProjectIDs?.isEmpty == false }
  func referencesProject(_ id: UUID) -> Bool {
    projectID == id || additionalProjectIDs?.contains(id) == true
  }
}
