import Foundation

/// Sorts folders from the already-built summary snapshot. Pinned folders stay
/// above the rest; the person's chosen field and direction order each group.
enum FolderSorting {
  static func sorted(_ folders: [MemoraSpace], summaries: FolderSummaryIndex,
                     field: FolderSortField, ascending: Bool) -> [MemoraSpace] {
    folders.sorted { first, second in
      let firstPinned = first.pinnedAt != nil
      let secondPinned = second.pinnedAt != nil
      if firstPinned != secondPinned { return firstPinned }
      if field == .manual { return manualOrder(first, second) }

      let comparison = compare(first, second, summaries: summaries, field: field)
      if comparison != .orderedSame {
        return ascending ? comparison == .orderedAscending : comparison == .orderedDescending
      }
      return manualOrder(first, second)
    }
  }

  /// Manual siblings keep the stored sortOrder inside their pinned group.
  /// Nil orders sort after explicit ones, like the original tree.
  static func manualOrder(_ first: MemoraSpace, _ second: MemoraSpace) -> Bool {
    let firstOrder = first.sortOrder ?? Int.max
    let secondOrder = second.sortOrder ?? Int.max
    if firstOrder != secondOrder { return firstOrder < secondOrder }
    let byName = first.name.localizedStandardCompare(second.name)
    if byName != .orderedSame { return byName == .orderedAscending }
    return first.id.uuidString < second.id.uuidString
  }

  /// Siblings the person can move a folder across with 上へ/下へ. Pinned and
  /// unpinned groups are separate, so a pinned folder never drops into the
  /// ordinary group through a reorder.
  static func manualGroup(for folder: MemoraSpace, in siblings: [MemoraSpace]) -> [MemoraSpace] {
    let pinned = folder.pinnedAt != nil
    return siblings.filter { ($0.pinnedAt != nil) == pinned }.sorted(by: manualOrder)
  }

  static func manualChildren(of parentID: UUID?, in spaces: [MemoraSpace]) -> [MemoraSpace] {
    spaces
      .filter { $0.parentFolderID == parentID && $0.archivedAt == nil }
      .sorted { first, second in
        let firstPinned = first.pinnedAt != nil
        let secondPinned = second.pinnedAt != nil
        if firstPinned != secondPinned { return firstPinned }
        return manualOrder(first, second)
      }
  }

  private static func compare(_ first: MemoraSpace, _ second: MemoraSpace,
                              summaries: FolderSummaryIndex, field: FolderSortField) -> ComparisonResult {
    switch field {
    case .updated:
      let firstDate = summaries[first.id].latestActivity ?? .distantPast
      let secondDate = summaries[second.id].latestActivity ?? .distantPast
      if firstDate == secondDate { return .orderedSame }
      return firstDate < secondDate ? .orderedAscending : .orderedDescending
    case .created:
      let firstDate = first.createdAt ?? .distantPast
      let secondDate = second.createdAt ?? .distantPast
      if firstDate == secondDate { return .orderedSame }
      return firstDate < secondDate ? .orderedAscending : .orderedDescending
    case .name:
      return first.name.localizedStandardCompare(second.name)
    case .manual:
      return .orderedSame
    }
  }
}
