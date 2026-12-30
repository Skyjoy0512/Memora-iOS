import Foundation

/// What the app knows about how a task got here and when it last moved. Kept
/// apart from the task's own fields, because nothing in it was typed in.
struct TaskTrail: Hashable, Codable {
  /// Why it was filed, or left to be asked about. A `TaskIntake.Reason`.
  var reason: String?
  /// Who the record said would do it, as it was said.
  var spokenOwner: String?
  /// The line it was taken on or asked for.
  var segmentID: UUID?
  /// Later records of the same meeting that brought it up again.
  var laterMeetingIDs: [UUID]?
  /// The date before the last meeting changed it.
  var earlierDueDate: Date?
  /// The person chose the date themselves, so a meeting no longer changes it.
  var dueSetByHand: Bool?
  /// The person said whose it is, so it is never asked or moved again.
  var ownerSetByHand: Bool?
  var createdAt: Date?
  /// The last time the person, or a meeting, touched it.
  var movedAt: Date?
}

extension MemoraTask {
  static let restingAfter: TimeInterval = 14 * 24 * 60 * 60

  /// Nobody has touched it for two weeks and no date is waiting. Kept, but out
  /// of the way of what is actually moving.
  func isResting(recordedAt: Date?, now: Date = .now) -> Bool {
    guard !isCompleted, let last = [trail?.createdAt, trail?.movedAt, recordedAt].compactMap(\.self).max() else { return false }
    let limit = now.addingTimeInterval(-Self.restingAfter)
    return last < limit && (dueDate ?? .distantPast) < limit && (workDate ?? .distantPast) < limit
  }

  mutating func markMoved(_ now: Date = .now) {
    var value = trail ?? TaskTrail()
    value.movedAt = now
    trail = value
  }
}
