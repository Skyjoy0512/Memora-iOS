import Foundation

/// One web topic the person asked Memora to watch. Nothing is searched until
/// the person taps 更新を確認; the last result is kept only as public titles and
/// URLs, never as private record content.
struct ResearchWatch: Identifiable, Codable, Hashable, Sendable {
  static let maximumTopicLength = 200
  static let maximumEntries = 24

  var id = UUID()
  var topic: String
  var projectID: UUID?
  var lastCheckedAt: Date?
  var lastEntries: [ResearchWatchEntry] = []
  var createdAt = Date.now

  var isValid: Bool {
    let cleaned = topic.trimmingCharacters(in: .whitespacesAndNewlines)
    return !cleaned.isEmpty && cleaned.count <= Self.maximumTopicLength
  }
}

struct ResearchWatchEntry: Codable, Hashable, Sendable {
  var url: String
  var title: String
  var publishedAt: Date?
}

/// What changed since the previous check. A result whose title changed but whose
/// URL stayed is not new; the URL is the identity of a web source.
struct ResearchWatchDiff: Equatable, Sendable {
  var added: [ResearchWatchEntry] = []
  var removed: [ResearchWatchEntry] = []
  var unchanged = 0

  var isEmpty: Bool { added.isEmpty && removed.isEmpty }
}

enum ResearchWatchDiffBuilder {
  static func diff(previous: [ResearchWatchEntry],
                   current: [ResearchWatchEntry]) -> ResearchWatchDiff {
    var previousByURL: [String: ResearchWatchEntry] = [:]
    var order: [String] = []
    for entry in previous where previousByURL[entry.url] == nil {
      previousByURL[entry.url] = entry
      order.append(entry.url)
    }
    var currentByURL: [String: ResearchWatchEntry] = [:]
    var currentOrder: [String] = []
    for entry in current where currentByURL[entry.url] == nil {
      currentByURL[entry.url] = entry
      currentOrder.append(entry.url)
    }
    var result = ResearchWatchDiff()
    for url in currentOrder {
      if previousByURL[url] == nil, let entry = currentByURL[url] {
        result.added.append(entry)
      } else {
        result.unchanged += 1
      }
    }
    for url in order where currentByURL[url] == nil {
      if let entry = previousByURL[url] { result.removed.append(entry) }
    }
    return result
  }
}
