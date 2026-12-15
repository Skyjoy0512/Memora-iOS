import Foundation

/// Finds the transcript line that was active at a playback time.
///
/// The previous implementation walked the whole transcript on every playback
/// tick. This keeps a min-tree over the original order, so a lookup selects the
/// rightmost line whose timestamp is not after the requested time. That matches
/// `last { $0.timestamp <= time }` even when timestamps are duplicated, missing,
/// unsorted, or non-finite, while costing O(log n) per tick.
struct TranscriptActiveSegmentIndex {
  private let leafCount: Int
  private let minimums: [TimeInterval]
  private let ids: [UUID]
  private let timestamps: [TimeInterval]

  init(_ segments: [TranscriptSegment]) {
    ids = segments.map(\.id)
    timestamps = segments.map(\.timestamp)
    var count = 1
    while count < segments.count { count <<= 1 }
    leafCount = count
    var tree = Array(repeating: TimeInterval.infinity, count: count * 2)
    for (index, segment) in segments.enumerated() {
      // NaN comparisons are always false, so a NaN entry can never be active.
      tree[count + index] = segment.timestamp.isNaN ? .infinity : segment.timestamp
    }
    if segments.count > 0 {
      for node in stride(from: count - 1, through: 1, by: -1) {
        tree[node] = min(tree[node * 2], tree[node * 2 + 1])
      }
    }
    minimums = tree
  }

  var isEmpty: Bool { ids.isEmpty }

  func activeSegmentID(at time: TimeInterval) -> UUID? {
    guard !ids.isEmpty else { return nil }
    if !time.isFinite {
      // Playback time is finite in normal operation; keep exact legacy behavior
      // for NaN and infinite inputs instead of relying on the tree sentinel.
      guard !time.isNaN else { return nil }
      let index = ids.indices.last { candidate in
        let timestamp = timestamps[candidate]
        return !timestamp.isNaN && timestamp <= time
      }
      return index.map { ids[$0] }
    }
    guard minimums[1] <= time else { return nil }
    var node = 1
    while node < leafCount {
      let right = node * 2 + 1
      if minimums[right] <= time {
        node = right
      } else {
        node *= 2
      }
    }
    let index = node - leafCount
    guard ids.indices.contains(index) else { return nil }
    return ids[index]
  }
}
