import Foundation

/// Per-folder summary map. A screen builds it once from the current records
/// and reads every card and row from the same snapshot.
struct FolderSummaryIndex: Equatable, Sendable {
  private(set) var summaries: [UUID: FolderSummary] = [:]

  subscript(folderID: UUID) -> FolderSummary {
    summaries[folderID] ?? FolderSummary()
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

  private static func latest(_ first: Date?, _ second: Date) -> Date {
    guard let first else { return second }
    return max(first, second)
  }
}
