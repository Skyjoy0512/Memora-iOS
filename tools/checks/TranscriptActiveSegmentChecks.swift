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
    print("TranscriptActiveSegmentChecks: passed (empty, sorted, duplicate, missing, unsorted, NaN, negative, infinite, 1/3/8/24h parity with last-where semantics)")
  }
}
