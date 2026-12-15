import Foundation

@main
struct CollectionPerformanceChecks {
  static let fixedNow = Date(timeIntervalSince1970: 1_798_588_800) // 2026-12-29 UTC
  static let calendar: Calendar = {
    var value = Calendar(identifier: .gregorian)
    value.timeZone = TimeZone(secondsFromGMT: 0)!
    return value
  }()

  static func main() {
    FileHandle.standardError.write(Data("CollectionPerformanceChecks locale=\(Locale.current.identifier)\n".utf8))
    let longTitle = String(repeating: "日本語の長い会議タイトル", count: 4)
    for count in [0, 10, 100, 1_000, 5_000, 10_000, 50_000] {
      let meetings = (0..<count).map { number in
        Meeting(id: UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", number + 1))!,
          title: "\(longTitle) \(number)",
          createdAt: fixedNow.addingTimeInterval(-Double(number + 2) * 86_400),
          decisions: [number.isMultiple(of: 3) ? "予算を決定" : ""], openQuestions: ["納期"],
          notes: "確認", summary: "概要", transcript: [TranscriptSegment(text: "箱根旅行の移動時間")])
      }
      let tasks = meetings.enumerated().flatMap { offset, meeting in
        [MemoraTask(title: "予算 \(offset)", meetingID: meeting.id), MemoraTask(title: "納期", meetingID: meeting.id)]
      } + [MemoraTask(title: "未所属", meetingID: nil)]

      if count <= 1_000 {
        for words in [[], ["予算"], ["移動", "納期"], ["一致しない"]] {
          precondition(MeetingRanking.rank(meetings: meetings, words: words, tasks: tasks)
            == LegacyRanking.rank(meetings: meetings, words: words, tasks: tasks))
        }
      }

      // HomeMinutes pages older history once: the paged path stops after
      // pageSize records while the full path is used for search.
      let full = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar, pastLimit: nil)
      let fullCount = (full.recent + full.past).reduce(0) { $0 + $1.meetings.count }
      precondition(fullCount == count, "full grouping lost records at \(count)")
      precondition(!full.hasMorePast)
      let paged = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar)
      let pagedCount = (paged.recent + paged.past).reduce(0) { $0 + $1.meetings.count }
      let expectedPaged = min(count, HomeMinutes.pageSize)
      precondition(pagedCount == expectedPaged, "paged grouping expected \(expectedPaged), got \(pagedCount) at \(count)")
      precondition(paged.hasMorePast == (count > HomeMinutes.pageSize))
      precondition(paged.past.flatMap(\.meetings).map(\.id)
                   == Array(full.past.flatMap(\.meetings).map(\.id).prefix(HomeMinutes.pageSize)),
                   "paged early stop lost or reordered records at \(count)")
      precondition(paged.recent.map(\.id) == full.recent.map(\.id))

      if count >= 10 {
        let samples = count <= 1_000 ? 21 : 5
        if count <= 1_000 {
          benchmark("ranking", count: count, samples: samples) {
            MeetingRanking.rank(meetings: meetings, words: ["予算", "移動"], tasks: tasks).count
          }
        }
        benchmark("home-minutes-full", count: count, samples: samples) {
          let groups = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar, pastLimit: nil)
          return (groups.recent + groups.past).count
        }
        benchmark("home-minutes-paged", count: count, samples: samples) {
          let groups = HomeMinutes.groups(meetings, now: fixedNow, calendar: calendar)
          return (groups.recent + groups.past).count
        }
      }
    }
    print("CollectionPerformanceChecks: passed (0/10/100/1,000/5,000/10,000/50,000; ranking parity through 1,000; paged prefix parity; timing recorded; host fixture only)")
  }

  static func benchmark(_ name: String, count: Int, samples sampleCount: Int, work: () -> Int) {
    var samples: [Double] = []
    for _ in 0..<sampleCount {
      let start = ContinuousClock.now
      precondition(work() >= 0)
      let duration = start.duration(to: .now).components
      samples.append(Double(duration.seconds) * 1_000 + Double(duration.attoseconds) / 1e15)
    }
    samples.sort()
    let median = samples[samples.count / 2]
    let p95Index = max(0, Int(ceil(Double(samples.count) * 0.95)) - 1)
    print(String(format: "%@,%d,median=%.3f,p95=%.3f,max=%.3f", name, count, median, samples[p95Index], samples[samples.count - 1]))
  }
}

// Ranking/grouping use only these fields; fixtures isolate the algorithms from
// UIKit, permissions and persistence.
struct Meeting: Equatable {
  var id: UUID
  var title: String
  var createdAt: Date
  var decisions: [String]
  var openQuestions: [String]
  var notes: String
  var summary: String
  var transcript: [TranscriptSegment]
}
struct TranscriptSegment: Equatable { var text: String }
struct MemoraTask { var title: String; var meetingID: UUID? }
