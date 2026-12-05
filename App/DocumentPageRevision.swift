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
    return String(text.replacingOccurrences(of: "\n", with: " ").prefix(140))
  }
}
