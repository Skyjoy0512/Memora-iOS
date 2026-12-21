import Foundation

struct Meeting: Equatable {
  var id: UUID
  var createdAt: Date
  var status: String
}

@main
@MainActor
struct MeetingOrderCacheChecks {
  static func main() {
    let base = Date(timeIntervalSince1970: 1_700_000_000)
    let meetings = (0..<200).map { index in
      Meeting(id: UUID(), createdAt: base.addingTimeInterval(Double(index % 50) * 60), status: "ready")
    }
    let cache = MeetingOrderCache()
    let initial = cache.newestFirst(from: meetings)
    precondition(initial.count == meetings.count && cache.sortBuildCount == 1 && cache.positionBuildCount == 1)
    precondition(cache.newestFirst(from: meetings) == initial && cache.sortBuildCount == 1)

    var current = meetings
    let targetIndex = current.firstIndex { $0.id == initial[10].id }!
    for tick in 0..<20 {
      current[targetIndex].status = "進捗 \(tick)"
      let applied = cache.applyTransientUpdate(meetings: current, index: targetIndex)
      precondition(applied)
      precondition(cache.sortBuildCount == 1 && cache.positionBuildCount == 1,
                   "progress ticks must not re-sort or rebuild the position table")
    }
    precondition(cache.sorted?.first { $0.id == current[targetIndex].id }?.status == "ready",
                 "progress ticks must stay in the overlay instead of copying the full sorted array")
    let refreshed = cache.newestFirst(from: current)
    precondition(refreshed[10].status == "進捗 19", "the cached row must carry the current progress label")
    precondition(cache.sortBuildCount == 1 && cache.positionBuildCount == 1)

    // A transient change that moves a record falls back to a real sort only
    // then; a stored change invalidates once and rebuilt for the next read.
    var moved = current
    moved[targetIndex].createdAt = base.addingTimeInterval(100_000)
    precondition(!cache.applyTransientUpdate(meetings: moved, index: targetIndex))
    let resorted = cache.newestFirst(from: moved)
    precondition(resorted.first?.id == moved[targetIndex].id && cache.sortBuildCount == 2)

    cache.invalidate()
    _ = cache.newestFirst(from: moved)
    precondition(cache.sortBuildCount == 3 && cache.positionBuildCount == 3)
    print("MeetingOrderCacheChecks: passed (production newest-first cache; 20 transient progress updates kept sort=1/position=1, moved-record fallback and stored invalidation rebuild once; host fixture)")
  }
}
