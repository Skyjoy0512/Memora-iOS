import Foundation

extension Meeting {
  var folderReferences: FolderReferences {
    get { FolderReferences(canonical: spaceID, additional: additionalSpaceIDs) }
    set {
      spaceID = newValue.canonical
      additionalSpaceIDs = newValue.additional.isEmpty ? nil : newValue.additional
      if !isFiledInAnyFolder, isProjectOnlyInLibrary {
        libraryVisibility = .visible
      }
    }
  }

  /// Removes one folder reference; the recording, its audio and every other
  /// folder stay as they are.
  mutating func removeFolderReference(_ id: UUID, fallback: UUID? = nil) {
    var references = folderReferences
    references.remove(id, fallback: fallback)
    folderReferences = references
  }
}

extension MemoraDocument {
  var folderReferences: FolderReferences {
    get { FolderReferences(canonical: spaceID, additional: additionalSpaceIDs) }
    set {
      spaceID = newValue.canonical
      additionalSpaceIDs = newValue.additional.isEmpty ? nil : newValue.additional
      if !isFiledInAnyFolder, isProjectOnlyInLibrary {
        libraryVisibility = .visible
      }
    }
  }

  mutating func removeFolderReference(_ id: UUID, fallback: UUID? = nil) {
    var references = folderReferences
    references.remove(id, fallback: fallback)
    folderReferences = references
  }
}
