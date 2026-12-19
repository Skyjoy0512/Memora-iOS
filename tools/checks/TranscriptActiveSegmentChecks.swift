import Foundation

@main
struct TranscriptActiveSegmentChecks {
  static func main() {
    let ids = (0..<8).map { _ in UUID() }
    func segment(_ index: Int, _ timestamp: TimeInterval) -> TranscriptSegment {
      TranscriptSegment(id: ids[index], speaker: "話者", speakerIsCertain: true,
                        timestamp: timestamp, text: "行\(index)")
    }

    let cases: [(String, [TranscriptSegment])] = [
      ("empty", []),
      ("sorted", [segment(0, 0), segment(1, 15), segment(2, 30), segment(3, 45)]),
      ("duplicate", [segment(0, 0), segment(1, 15), segment(2, 15), segment(3, 30)]),
      ("missing-zero", [segment(0, 0), segment(1, 0), segment(2, 20)]),
      ("unsorted", [segment(0, 30), segment(1, 5), segment(2, 15), segment(3, 5)]),
      ("unsorted-duplicate", [segment(0, 15), segment(1, 5), segment(2, 15), segment(3, 5), segment(4, 20)]),
      ("nan", [segment(0, 0), segment(1, .nan), segment(2, 10), segment(3, .nan), segment(4, 5)]),
      ("negative", [segment(0, -5), segment(1, 0), segment(2, .nan), segment(3, -1)]),
      ("infinite", [segment(0, 0), segment(1, .infinity), segment(2, 10), segment(3, 15)]),
    ]
    let probeTimes: [TimeInterval] = [-10, -5, -4, -1, 0, 1, 5, 9, 10, 14, 15, 16, 20, 29, 30, 45, 60, .nan, .infinity, -.infinity]

    for (name, segments) in cases {
      let index = TranscriptActiveSegmentIndex(segments)
      precondition(index.isEmpty == segments.isEmpty, "\(name): empty mismatch")
      for time in probeTimes {
        let expected = segments.last { $0.timestamp <= time }?.id
        let actual = index.activeSegmentID(at: time)
        precondition(actual == expected, "\(name) at \(time): expected \(String(describing: expected)), got \(String(describing: actual))")
      }
    }

    // Synthetic long recordings: 1h, 3h, 8h and 24h at one segment every 15s.
    for hours in [1, 3, 8, 24] {
      let seconds = Double(hours * 3_600)
      let count = hours * 240
      let segments = (0..<count).map { index in
        TranscriptSegment(id: UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", index + 1))!,
                          speaker: "話者", speakerIsCertain: false,
                          timestamp: Double(index * 15), text: "発言\(index)")
      }
      let index = TranscriptActiveSegmentIndex(segments)
      for sample in stride(from: 0.0, through: seconds + 15, by: 7.5) {
        let expected = segments.last { $0.timestamp <= sample }?.id
        precondition(index.activeSegmentID(at: sample) == expected, "\(hours)h mismatch at \(sample)")
      }
      precondition(index.activeSegmentID(at: seconds + 100) == segments.last?.id)
      // A host timing log only; device playback performance is not claimed.
      let iterations = 10_000
      let start = ContinuousClock.now
      var hits = 0
      for step in 0..<iterations {
        let time = Double((step * 97) % max(hours * 3_600, 1))
        if index.activeSegmentID(at: time) != nil { hits += 1 }
      }
      let elapsed = start.duration(to: .now)
      let ms = Double(elapsed.components.seconds) * 1_000 + Double(elapsed.components.attoseconds) / 1e15
      precondition(hits > 0)
      print(String(format: "TranscriptActiveSegmentChecks %dh: %d segments, lookup median=%.4fms", hours, count, ms / Double(iterations)))
    }
    // Cache update/invalidation: unchanged playback inputs reuse the tree;
    // unrelated text/speaker edits keep it; identity, order or timestamp
    // changes rebuild and can never return a stale active segment.
    let cacheIDs = (0..<4).map { _ in UUID() }
    var cachedSegments = [
      TranscriptSegment(id: cacheIDs[0], speaker: "話者", speakerIsCertain: true, timestamp: 0, text: "旧テキスト"),
      TranscriptSegment(id: cacheIDs[1], speaker: "話者", speakerIsCertain: true, timestamp: 10, text: "二行目"),
      TranscriptSegment(id: cacheIDs[2], speaker: "話者", speakerIsCertain: true, timestamp: 20, text: "三行目"),
    ]
    let cache = TranscriptActiveSegmentIndexCache()
    let first = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 1, "first enabled lookup must build once")
    precondition(first.activeSegmentID(at: 15) == cacheIDs[1])
    let second = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 1, "unchanged transcript must reuse cache")
    precondition(second.activeSegmentID(at: 15) == cacheIDs[1])

    // Disabled playback returns an empty index without invalidating the cache.
    let disabled = cache.index(for: cachedSegments, isEnabled: false)
    precondition(disabled.isEmpty)
    precondition(cache.rebuildCount == 1)

    // Text and speaker edits do not affect the lookup index.
    cachedSegments[1].text = "編集後"
    cachedSegments[1].speaker = "別の話者"
    let edited = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 1, "text/speaker edits must not rebuild")
    precondition(edited.activeSegmentID(at: 15) == cacheIDs[1])

    // A timestamp change invalidates and changes the active line.
    cachedSegments[1].timestamp = 25
    let retimed = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 2)
    precondition(retimed.activeSegmentID(at: 15) == cacheIDs[0], "stale timestamp must not be returned")
    precondition(retimed.activeSegmentID(at: 22) == cacheIDs[2])

    // Replacing an id invalidates and exposes only the new identity.
    let replacementID = UUID()
    cachedSegments[2].id = replacementID
    let replaced = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 3)
    precondition(replaced.activeSegmentID(at: 22) == replacementID)

    // Reordering, removal and append all invalidate while preserving legacy
    // rightmost semantics.
    cachedSegments.swapAt(0, 1)
    let reordered = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 4)
    precondition(reordered.activeSegmentID(at: 22) == replacementID)
    cachedSegments.removeLast()
    let removed = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 5)
    precondition(removed.activeSegmentID(at: 22) == cacheIDs[0])
    cachedSegments.append(TranscriptSegment(id: cacheIDs[3], speaker: "話者", speakerIsCertain: false, timestamp: 22, text: "追加"))
    let appended = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 6)
    precondition(appended.activeSegmentID(at: 22) == cacheIDs[3])

    // Mutating while disabled must be detected on the next enabled lookup.
    let mutatedDisabled = cache.index(for: cachedSegments, isEnabled: false)
    precondition(mutatedDisabled.isEmpty)
    cachedSegments[0].timestamp = .nan
    let afterDisabledMutation = cache.index(for: cachedSegments, isEnabled: true)
    precondition(cache.rebuildCount == 7)
    precondition(afterDisabledMutation.activeSegmentID(at: 22) == cacheIDs[3])
    precondition(afterDisabledMutation.activeSegmentID(at: 30) == cacheIDs[3])

    // Measure the cost an active body pays when it reuses an unchanged 24 h
    // transcript: compare all ids/timestamps plus an O(log n) lookup. This is
    // a host CPU timing only, not a device frame-rate claim.
    let longSegments = (0..<5_760).map { index in
      TranscriptSegment(id: UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", index + 1))!,
                        speaker: "話者", speakerIsCertain: false,
                        timestamp: Double(index * 15), text: "発言\(index)")
    }
    let longCache = TranscriptActiveSegmentIndexCache()
    _ = longCache.index(for: longSegments, isEnabled: true)
    let cacheIterations = 2_000
    var cacheSamples: [Double] = []
    for _ in 0..<21 {
      let start = ContinuousClock.now
      var hits = 0
      for step in 0..<cacheIterations {
        if longCache.index(for: longSegments, isEnabled: true).activeSegmentID(at: Double((step * 97) % 86_400)) != nil {
          hits += 1
        }
      }
      precondition(hits > 0)
      let parts = start.duration(to: .now).components
      let ms = Double(parts.seconds) * 1_000 + Double(parts.attoseconds) / 1e15
      cacheSamples.append(ms / Double(cacheIterations))
    }
    cacheSamples.sort()
    let cacheMedian = cacheSamples[cacheSamples.count / 2]
    let cacheP95 = cacheSamples[min(cacheSamples.count - 1, Int(Double(cacheSamples.count) * 0.95))]
    print(String(format: "TranscriptActiveSegmentChecks 24h unchanged cache: 5760 segments, cache+lookup median=%.4fms p95=%.4fms per body evaluation (host CPU)", cacheMedian, cacheP95))

    print("TranscriptActiveSegmentChecks: passed (empty, sorted, duplicate, missing, unsorted, NaN, negative, infinite, 1/3/8/24h parity with last-where semantics, cache reuse/invalidation)")
  }
}
