import Foundation

/// One rule for dropping a folder from an item, shared by records, documents
/// and sources. Deleting a folder and removing one reference differ only in the
/// fallback: a deleted folder hands its items to its parent, while an explicit
/// unlink has none. Neither ever removes the item itself, and neither lets a
/// reference appear twice.
struct FolderReferences: Equatable {
  /// The folder the item is filed in; the first one shown.
  var canonical: UUID?
  /// Further folders that reference the same item.
  var additional: [UUID]

  init(canonical: UUID?, additional: [UUID]? = nil) {
    self.canonical = canonical
    var seen: Set<UUID> = canonical.map { [$0] } ?? []
    var result: [UUID] = []
    for id in additional ?? [] where seen.insert(id).inserted {
      result.append(id)
    }
    self.additional = result
  }

  /// Process order: canonical, then the references as they were added.
  var all: [UUID] {
    ([canonical].compactMap { $0 } + additional)
  }

  var isEmpty: Bool { canonical == nil && additional.isEmpty }

  /// Removes exactly one folder. When that folder was the canonical one, the
  /// fallback (a deleted folder's parent) takes its place; otherwise the first
  /// remaining reference is promoted. With neither, the item becomes unfiled.
  mutating func remove(_ id: UUID, fallback: UUID? = nil) {
    var remaining = additional.filter { $0 != id }
    if canonical == id {
      if let fallback, fallback != id {
        canonical = fallback
        remaining.removeAll { $0 == fallback }
      } else if let promoted = remaining.first {
        canonical = promoted
        remaining.removeAll { $0 == promoted }
      } else {
        canonical = nil
      }
    }
    additional = remaining
  }
}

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
