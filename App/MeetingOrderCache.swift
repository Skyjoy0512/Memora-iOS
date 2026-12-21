import Foundation

/// The newest-first meeting list and its identity positions, reused until a
/// stored change or a transient update that moves a record. A progress label
/// refreshes only the cached row, so a Home re-evaluation neither re-sorts the
/// archive nor rebuilds the ID position table.
@MainActor
final class MeetingOrderCache {
  private(set) var sorted: [Meeting]?
  private(set) var positions: [UUID: Int]?
  private(set) var sortBuildCount = 0
  private(set) var positionBuildCount = 0

  func newestFirst(from meetings: [Meeting]) -> [Meeting] {
    if let sorted { return sorted }
    let startedAt = Date()
    let ordered = meetings.sorted { $0.createdAt > $1.createdAt }
    let table = Dictionary(ordered.enumerated().map { ($0.element.id, $0.offset) },
                           uniquingKeysWith: { first, _ in first })
    sorted = ordered
    positions = table
    sortBuildCount += 1
    positionBuildCount += 1
    #if canImport(UIKit)
    PerformanceLog.recordFromAnyThread(
      "一覧（議事録並べ替え）",
      milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
      count: ordered.count
    )
    #endif
    return ordered
  }

  func invalidate() {
    sorted = nil
    positions = nil
  }

  /// Updates one row in place for a transient change. Returns false when the
  /// change moved the record (createdAt changed) or the cache was inconsistent;
  /// the caller's observable collection still publishes the updated record.
  @discardableResult
  func applyTransientUpdate(meetings: [Meeting], index: Int) -> Bool {
    guard index < meetings.count else {
      invalidate()
      return false
    }
    guard var current = sorted else { return true }
    let updated = meetings[index]
    guard let position = positions?[updated.id], position < current.count,
          current[position].id == updated.id,
          current[position].createdAt == updated.createdAt else {
      invalidate()
      return false
    }
    current[position] = updated
    sorted = current
    return true
  }
}
