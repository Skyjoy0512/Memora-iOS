import Foundation

/// A watch compares web results by URL. A title that changed is not a new
/// source; a URL that changed is new even when the title stayed.
@main
struct ResearchWatchChecks {
  static func main() {
    let a = ResearchWatchEntry(url: "https://a.example", title: "A")
    let b = ResearchWatchEntry(url: "https://b.example", title: "B")
    let c = ResearchWatchEntry(url: "https://c.example", title: "C")

    let diff = ResearchWatchDiffBuilder.diff(previous: [a, b], current: [a, c])
    precondition(diff.added == [c])
    precondition(diff.removed == [b])
    precondition(diff.unchanged == 1)
    precondition(!diff.isEmpty)

    let renamed = ResearchWatchDiffBuilder.diff(
      previous: [a], current: [ResearchWatchEntry(url: a.url, title: "A renamed")])
    precondition(renamed.isEmpty, "a title change was treated as a new source")
    precondition(renamed.unchanged == 1)

    let moved = ResearchWatchDiffBuilder.diff(
      previous: [a], current: [ResearchWatchEntry(url: "https://a2.example", title: a.title)])
    precondition(moved.added.count == 1 && moved.removed.count == 1,
                 "a URL change was not a new source")

    let duplicates = ResearchWatchDiffBuilder.diff(previous: [], current: [a, a])
    precondition(duplicates.added.count == 1, "a duplicate URL was counted twice")

    precondition(ResearchWatchDiffBuilder.diff(previous: [a, b], current: []).removed == [a, b])
    precondition(ResearchWatchDiffBuilder.diff(previous: [], current: [a, b]).added == [a, b])
    precondition(ResearchWatchDiffBuilder.diff(previous: [a], current: [a]).isEmpty)

    var watch = ResearchWatch(topic: "生成AIの規制")
    precondition(watch.isValid)
    watch.topic = "   "
    precondition(!watch.isValid)
    watch.topic = String(repeating: "あ", count: ResearchWatch.maximumTopicLength + 1)
    precondition(!watch.isValid)

    let encoded = try! JSONEncoder().encode(ResearchWatch(topic: "生成AIの規制", lastEntries: [a]))
    let decoded = try! JSONDecoder().decode(ResearchWatch.self, from: encoded)
    precondition(decoded.topic == "生成AIの規制" && decoded.lastEntries == [a])
    print("ResearchWatchChecks: passed (URL identity, title changes ignored, additions/removals, duplicates, empty sides, bounds and Codable)")
  }
}
