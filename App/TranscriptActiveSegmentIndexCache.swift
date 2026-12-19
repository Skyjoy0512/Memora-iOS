import Foundation

/// Reuses the transcript playback-line index across view body evaluations.
///
/// `MeetingTranscriptContent` re-evaluates whenever the model or its own state
/// changes, but the index only depends on segment identities and timestamps.
/// Comparing those fields avoids rebuilding the min-tree for unrelated body
/// updates; any change to an id, timestamp, order or count invalidates it.
final class TranscriptActiveSegmentIndexCache {
  private var cachedIDs: [UUID] = []
  private var cachedTimestamps: [TimeInterval] = []
  private var cachedIndex = TranscriptActiveSegmentIndex([])
  private(set) var rebuildCount = 0

  func index(for segments: [TranscriptSegment], isEnabled: Bool) -> TranscriptActiveSegmentIndex {
    guard isEnabled else { return TranscriptActiveSegmentIndex([]) }
    if cachedIDs.count == segments.count {
      var matches = true
      for position in segments.indices {
        let segment = segments[position]
        if segment.id != cachedIDs[position]
          || segment.timestamp.bitPattern != cachedTimestamps[position].bitPattern {
          matches = false
          break
        }
      }
      if matches { return cachedIndex }
    }
    cachedIDs = segments.map(\.id)
    cachedTimestamps = segments.map(\.timestamp)
    cachedIndex = TranscriptActiveSegmentIndex(segments)
    rebuildCount += 1
    return cachedIndex
  }
}
