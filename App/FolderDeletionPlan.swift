import Foundation

/// The complete in-memory result of deleting one or more folders. Nothing here
/// touches storage: callers encode the candidate state, commit it once, and
/// only publish it after the store accepted the whole transaction.
struct FolderDeletionPlan: Equatable {
  let removedIDs: Set<UUID>
  let fallbackByFolderID: [UUID: UUID]
  let remainingSpaces: [MemoraSpace]

  /// The nearest surviving ancestor of a removed folder, or nil at the root.
  func fallback(for folderID: UUID) -> UUID? {
    removedIDs.contains(folderID) ? fallbackByFolderID[folderID] : folderID
  }

  init?(ids: Set<UUID>, spaces: [MemoraSpace]) {
    guard !ids.isEmpty else { return nil }
    let byID = Dictionary(spaces.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    guard ids.allSatisfy({ byID[$0] != nil }) else { return nil }

    func survivingAncestor(of id: UUID) -> UUID? {
      var seen: Set<UUID> = [id]
      var current = byID[id]?.parentFolderID
      while let parent = current, seen.insert(parent).inserted {
        guard let folder = byID[parent] else { return nil }
        if !ids.contains(parent) { return parent }
        current = folder.parentFolderID
      }
      return nil
    }

    var fallback: [UUID: UUID] = [:]
    for id in ids {
      if let ancestor = survivingAncestor(of: id) { fallback[id] = ancestor }
    }

    var remaining = spaces.filter { !ids.contains($0.id) }
    var promotedIDs: Set<UUID> = []
    var promotedDestinations: Set<UUID?> = []
    for index in remaining.indices {
      guard let parent = remaining[index].parentFolderID, ids.contains(parent) else { continue }
      let destination = fallback[parent]
      remaining[index].parentFolderID = destination
      promotedIDs.insert(remaining[index].id)
      promotedDestinations.insert(destination)
    }

    // Promoted folders join the end of their destination's manual order. Their
    // previous relative order is kept, and existing survivors keep theirs.
    func manualOrder(_ first: MemoraSpace, _ second: MemoraSpace) -> Bool {
      let firstOrder = first.sortOrder ?? Int.max
      let secondOrder = second.sortOrder ?? Int.max
      if firstOrder != secondOrder { return firstOrder < secondOrder }
      let names = first.name.localizedStandardCompare(second.name)
      if names != .orderedSame { return names == .orderedAscending }
      return first.id.uuidString < second.id.uuidString
    }
    for destination in promotedDestinations {
      let childIndices = remaining.indices.filter { remaining[$0].parentFolderID == destination }
      let existing = childIndices.filter { !promotedIDs.contains(remaining[$0].id) }
        .map { remaining[$0] }.sorted(by: manualOrder)
      let promoted = childIndices.filter { promotedIDs.contains(remaining[$0].id) }
        .map { remaining[$0] }.sorted(by: manualOrder)
      for (order, folder) in (existing + promoted).enumerated() {
        guard let index = remaining.firstIndex(where: { $0.id == folder.id }) else { continue }
        remaining[index].sortOrder = order
      }
    }

    self.removedIDs = ids
    self.fallbackByFolderID = fallback
    self.remainingSpaces = remaining
  }
}
