import Foundation

/// Finding a word in one transcript and stepping through the lines that have it.
struct TranscriptSearch: Equatable, Sendable {
  var query = ""
  private(set) var matches: [UUID] = []
  private(set) var position = 0

  var current: UUID? { matches.indices.contains(position) ? matches[position] : nil }
  var label: String { matches.isEmpty ? (hasQuery ? "なし" : "") : "\(position + 1) / \(matches.count)" }
  var hasQuery: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

  /// Every word has to be in the line. Width, case and the space between do not matter.
  mutating func update(in transcript: [TranscriptSegment]) {
    let kept = current
    let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
    matches = words.isEmpty ? [] : transcript.filter { segment in
      words.allSatisfy {
        segment.text.range(of: $0, options: [.caseInsensitive, .widthInsensitive, .diacriticInsensitive]) != nil
      }
    }.map(\.id)
    position = kept.flatMap { matches.firstIndex(of: $0) } ?? 0
  }

  mutating func step(_ amount: Int) {
    guard !matches.isEmpty else { return }
    position = (position + amount + matches.count) % matches.count
  }
}
