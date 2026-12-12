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
