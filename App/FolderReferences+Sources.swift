import Foundation

extension ProjectSource {
  var folderReferences: FolderReferences {
    get { FolderReferences(canonical: projectID, additional: additionalProjectIDs) }
    set {
      projectID = newValue.canonical
      additionalProjectIDs = newValue.additional.isEmpty ? nil : newValue.additional
      if !referencesAnyProject, isProjectOnlyInLibrary {
        libraryVisibility = .visible
      }
    }
  }

  /// Removing the canonical owner promotes another reference, exactly as a
  /// record or a document does, so one folder's removal never makes the source
  /// look unfiled while it still belongs somewhere.
  mutating func removeFolderReference(_ id: UUID, fallback: UUID? = nil) {
    guard referencesProject(id) else { return }
    var references = folderReferences
    references.remove(id, fallback: fallback)
    folderReferences = references
  }
}
