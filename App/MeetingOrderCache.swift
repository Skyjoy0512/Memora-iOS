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
  /// Progress labels are held as a tiny overlay until someone actually asks
  /// for the ordered rows. Home does not observe transient record changes, so
  /// a tick stores one value here instead of copying the entire array.
  private var transientOverrides: [UUID: Meeting] = [:]

  var hasCachedOrder: Bool { sorted != nil }

  /// Returns the cached order with any pending transient rows applied. The
  /// copy happens only when a reader asks for the list, not on each tick.
  func cachedNewestFirst() -> [Meeting]? {
    guard let sorted else { return nil }
    guard !transientOverrides.isEmpty else { return sorted }
    var updated = sorted
    if let positions {
      for (id, record) in transientOverrides {
        guard let position = positions[id], position < updated.count,
              updated[position].id == id, updated[position].createdAt == record.createdAt else {
          continue
        }
        updated[position] = record
      }
    }
    transientOverrides.removeAll(keepingCapacity: true)
    self.sorted = updated
    return updated
  }

  func newestFirst(from meetings: [Meeting]) -> [Meeting] {
    if let cached = cachedNewestFirst() { return cached }
    let startedAt = Date()
    let ordered = meetings.sorted { $0.createdAt > $1.createdAt }
    let table = Dictionary(ordered.enumerated().map { ($0.element.id, $0.offset) },
                           uniquingKeysWith: { first, _ in first })
    sorted = ordered
    positions = table
    transientOverrides.removeAll(keepingCapacity: true)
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
    transientOverrides.removeAll(keepingCapacity: true)
  }

  /// Updates one row for a transient change. Returns false when the change
  /// moved the record (createdAt changed) or the cache was inconsistent; the
  /// caller's observable collection still publishes the updated record.
  @discardableResult
  func applyTransientUpdate(meetings: [Meeting], index: Int?) -> Bool {
    guard let index, index < meetings.count else {
      invalidate()
      return false
    }
    guard let sorted, let positions else { return true }
    let updated = meetings[index]
    guard let position = positions[updated.id], position < sorted.count,
          sorted[position].id == updated.id,
          sorted[position].createdAt == updated.createdAt else {
      invalidate()
      return false
    }
    if transientOverrides.count >= 64, transientOverrides[updated.id] == nil {
      invalidate()
      return false
    }
    transientOverrides[updated.id] = updated
    return true
  }
}
