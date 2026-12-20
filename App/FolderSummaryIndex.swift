import Foundation

/// Per-folder summary map. A screen builds it once from the current records
/// and reads every card and row from the same snapshot.
struct FolderSummaryIndex: Equatable, Sendable {
  private(set) var summaries: [UUID: FolderSummary] = [:]
  /// Lightweight totals for the Library shortcuts. Built in the same single
  /// pass as folder summaries, without materializing or sorting entries.
  private(set) var allEntryCount = 0
  private(set) var unfiledEntryCount = 0

  subscript(folderID: UUID) -> FolderSummary {
    summaries[folderID] ?? FolderSummary()
  }

  mutating func recordEntryCount(folderIDs: [UUID], validFolderIDs: Set<UUID>) {
    allEntryCount += 1
    if folderIDs.allSatisfy({ !validFolderIDs.contains($0) }) {
      unfiledEntryCount += 1
    }
  }

  mutating func register(_ folderID: UUID, activity: Date? = nil) {
    var summary = summaries[folderID] ?? FolderSummary()
    if let activity {
      summary.latestActivity = Self.latest(summary.latestActivity, activity)
    }
    summaries[folderID] = summary
  }

  mutating func recordMeeting(_ folderID: UUID, date: Date) {
    var summary = summaries[folderID] ?? FolderSummary()
    summary.meetingCount += 1
    summary.latestActivity = Self.latest(summary.latestActivity, date)
    summaries[folderID] = summary
  }

  mutating func recordSource(_ folderID: UUID, date: Date) {
    var summary = summaries[folderID] ?? FolderSummary()
    summary.sourceCount += 1
    summary.latestActivity = Self.latest(summary.latestActivity, date)
    summaries[folderID] = summary
  }

  mutating func recordDocument(_ folderID: UUID, date: Date) {
    var summary = summaries[folderID] ?? FolderSummary()
    summary.documentCount += 1
    summary.latestActivity = Self.latest(summary.latestActivity, date)
    summaries[folderID] = summary
  }

  mutating func addChildFolder(to parentID: UUID) {
    var summary = summaries[parentID] ?? FolderSummary()
    summary.childFolderCount += 1
    summaries[parentID] = summary
  }

  /// A parent's latest activity includes all descendants, while direct counts
  /// stay direct. Built once per cache fill in O(folders) and guarded against
  /// cycles in stored legacy trees.
  mutating func propagateDescendantActivity(spaces: [MemoraSpace]) {
    let known = Set(spaces.map(\.id))
    var children: [UUID: [UUID]] = [:]
    for space in spaces {
      guard let parent = space.parentFolderID, known.contains(parent) else { continue }
      children[parent, default: []].append(space.id)
    }
    let direct = summaries
    var memo: [UUID: Date] = [:]
    var resolved: Set<UUID> = []
    func latest(_ id: UUID, path: inout Set<UUID>) -> Date? {
      if resolved.contains(id) { return memo[id] }
      guard path.insert(id).inserted else { return nil }
      var value = direct[id]?.latestActivity
      for child in children[id] ?? [] {
        if let childValue = latest(child, path: &path) {
          value = value.map { max($0, childValue) } ?? childValue
        }
      }
      path.remove(id)
      resolved.insert(id)
      memo[id] = value
      return value
    }
    var path: Set<UUID> = []
    for id in direct.keys where known.contains(id) {
      _ = latest(id, path: &path)
    }
    for id in known {
      guard let value = memo[id], summaries[id]?.latestActivity != value else { continue }
      summaries[id]?.latestActivity = value
    }
  }

  private static func latest(_ first: Date?, _ second: Date) -> Date {
    guard let first else { return second }
    return max(first, second)
  }
}
