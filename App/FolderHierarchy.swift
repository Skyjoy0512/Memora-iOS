import Foundation

/// The folder tree rules, kept free of the store so they can be exercised
/// without loading a database. A folder's depth starts at 1 at the root.
enum FolderHierarchy {
  static func children(of parentID: UUID?, in spaces: [MemoraSpace]) -> [MemoraSpace] {
    spaces
      .filter { $0.parentFolderID == parentID && $0.archivedAt == nil }
      .sorted { first, second in
        let firstPinned = first.pinnedAt != nil
        let secondPinned = second.pinnedAt != nil
        if firstPinned != secondPinned { return firstPinned }
        let firstOrder = first.sortOrder ?? Int.max
        let secondOrder = second.sortOrder ?? Int.max
        if firstOrder != secondOrder { return firstOrder < secondOrder }
        let byName = first.name.localizedStandardCompare(second.name)
        if byName != .orderedSame { return byName == .orderedAscending }
        return first.id.uuidString < second.id.uuidString
      }
  }

  static func depth(of id: UUID, in spaces: [MemoraSpace]) -> Int {
    var depth = 1
    var seen: Set<UUID> = [id]
    var current = spaces.first { $0.id == id }?.parentFolderID
    while let parent = current,
          let folder = spaces.first(where: { $0.id == parent }),
          !seen.contains(folder.id) {
      depth += 1
      seen.insert(folder.id)
      current = folder.parentFolderID
    }
    return depth
  }

  static func ancestors(of id: UUID, in spaces: [MemoraSpace]) -> [MemoraSpace] {
    var result: [MemoraSpace] = []
    var seen: Set<UUID> = [id]
    var current = spaces.first { $0.id == id }?.parentFolderID
    while let parent = current,
          let folder = spaces.first(where: { $0.id == parent }),
          !seen.contains(folder.id) {
      result.append(folder)
      seen.insert(folder.id)
      current = folder.parentFolderID
    }
    return result
  }

  /// The folder itself and everything below it. Children are grouped once so a
  /// large folder with many subfolders stays linear instead of rescanning every
  /// folder for every node.
  static func subtree(of id: UUID, in spaces: [MemoraSpace]) -> Set<UUID> {
    var childrenByParent: [UUID: [UUID]] = [:]
    childrenByParent.reserveCapacity(spaces.count)
    for space in spaces {
      guard let parent = space.parentFolderID else { continue }
      childrenByParent[parent, default: []].append(space.id)
    }
    var result: Set<UUID> = [id]
    var pending = [id]
    while let current = pending.popLast() {
      for child in childrenByParent[current] ?? [] where result.insert(child).inserted {
        pending.append(child)
      }
    }
    return result
  }

  static func subtreeHeight(of id: UUID, in spaces: [MemoraSpace]) -> Int {
    let children = spaces.filter { $0.parentFolderID == id }
    guard !children.isEmpty else { return 1 }
    return 1 + (children.map { subtreeHeight(of: $0.id, in: spaces) }.max() ?? 0)
  }

  /// A move is valid when the destination exists, is not inside the moved
  /// folder, and the deepest branch still fits under the limit.
  static func canMove(
    _ id: UUID,
    to parentID: UUID?,
    in spaces: [MemoraSpace],
    maximumDepth: Int
  ) -> Bool {
    guard spaces.contains(where: { $0.id == id }) else { return false }
    if let parentID {
      guard spaces.contains(where: { $0.id == parentID }),
            parentID != id,
            !subtree(of: id, in: spaces).contains(parentID) else { return false }
      let height = subtreeHeight(of: id, in: spaces)
      guard depth(of: parentID, in: spaces) + height <= maximumDepth else { return false }
    }
    return true
  }
}
