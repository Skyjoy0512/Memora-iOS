import Foundation

@main
struct FolderToneChecks {
  static func folder(_ name: String, tone: String? = nil, parent: UUID? = nil, created: Double) throws -> MemoraSpace {
    var values: [String: Any] = ["id": UUID().uuidString, "name": name, "symbol": "folder.folder"]
    if let tone { values["tone"] = tone }
    var space = try JSONDecoder().decode(MemoraSpace.self, from: JSONSerialization.data(withJSONObject: values))
    space.parentFolderID = parent
    space.createdAt = Date(timeIntervalSince1970: created)
    return space
  }

  static func main() throws {
    // Folders saved before colours existed still open, and get one each.
    var spaces = try (0..<7).map { try folder("F\($0)", created: Double(100 - $0)) }
    precondition(spaces.allSatisfy { $0.tone == nil })
    let filled = FolderToneAssigner.filled(spaces)
    precondition(Set(filled.compactMap(\.tone)).count == 7, "Seven folders must get seven colours")
    precondition(filled.map(\.id) == spaces.map(\.id), "Order must not change")
    precondition(filled.last?.tone == MemoraTone.assignmentOrder[0].rawValue, "Oldest gets the first colour")
    precondition(FolderToneAssigner.filled(filled) == filled, "A second pass must change nothing")

    // A chosen colour, a value from a newer version and subfolders stay.
    let child = try folder("child", parent: spaces[0].id, created: 200)
    spaces = [try folder("chosen", tone: "ha", created: 1), try folder("newer", tone: "future", created: 2), child]
    let kept = FolderToneAssigner.filled(spaces)
    precondition(kept.map(\.tone) == ["ha", "future", nil])

    // The next folder takes the colour used least.
    let used = try ["tsuchi", "sora", "ha"].enumerated().map { try folder($1, tone: $1, created: Double($0)) }
    precondition(FolderToneAssigner.next(among: used) == .wakaba)

    // Every colour, a subfolder, and an unknown newer value survive a backup.
    let backupSources = [
      try folder("known", tone: "ha", created: 1),
      try folder("next", tone: "sora", created: 2),
      child,
      try folder("unknown", tone: "future", created: 3)
    ]
    let backup = try JSONEncoder().encode(backupSources)
    let restored = try JSONDecoder().decode([MemoraSpace].self, from: backup)
    precondition(restored.map(\.tone) == backupSources.map(\.tone),
      "folder colours must survive backup serialization unchanged")
    print("Folder tone checks passed")
  }
}
