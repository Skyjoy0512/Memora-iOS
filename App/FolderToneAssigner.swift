import Foundation

/// Gives every top-level folder a colour that stays with it. Pure, so the
/// rule can be checked without the app.
enum FolderToneAssigner {
  /// The colour the fewest top-level folders use, in a fixed order.
  static func next(among spaces: [MemoraSpace]) -> MemoraTone {
    var uses: [MemoraTone: Int] = [:]
    for space in spaces where space.parentFolderID == nil {
      if let tone = space.tone.flatMap(MemoraTone.init(rawValue:)) { uses[tone, default: 0] += 1 }
    }
    let order = MemoraTone.assignmentOrder
    return order.min { uses[$0, default: 0] < uses[$1, default: 0] } ?? .tsuchi
  }

  /// Fills only missing colours of top-level folders, oldest first. A chosen
  /// colour, a value from a newer version and subfolders are left alone.
  static func filled(_ spaces: [MemoraSpace]) -> [MemoraSpace] {
    var result = spaces
    let missing = result.indices
      .filter { result[$0].parentFolderID == nil && result[$0].tone == nil }
      .sorted {
        let left = result[$0].createdAt ?? .distantPast
        let right = result[$1].createdAt ?? .distantPast
        return left == right ? result[$0].id.uuidString < result[$1].id.uuidString : left < right
      }
    for index in missing {
      result[index].tone = next(among: result).rawValue
    }
    return result
  }
}
