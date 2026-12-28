import Foundation

/// One earlier version of a hand-written page. Revisions are written when a
/// page editing session ends, so autosave does not create one per keystroke.
struct DocumentPageRevision: Identifiable, Hashable, Codable, Sendable {
  var id = UUID()
  var title: String
  var markdown: String
  /// The version this text replaced, not when the revision row was created.
  var savedAt: Date

  var preview: String {
    let text = markdown.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty else { return "" }
    let lines = text.components(separatedBy: .newlines).map { line in
      line.replacingOccurrences(of: "^#{1,6}\\s+", with: "", options: .regularExpression)
        .trimmingCharacters(in: .whitespaces)
    }.filter { !$0.isEmpty }
    return String(lines.joined(separator: " ").prefix(140))
  }
}
