import Foundation

/// Where an item belongs in the ordinary Library list. The Library shows what
/// was captured there; sources, recordings and pages made inside a project stay
/// with that project and are still found by search and used by its AI.
///
/// This is a display choice, not an access rule: it never decides whether a
/// record may be read, cited or sent to a model. Privacy stays with
/// `RecordPrivacy` and the workspace.
enum LibraryVisibility: String, Codable, Hashable, Sendable {
  case visible
  case projectOnly

  /// Older data carries no value. Keeping it visible is the conservative
  /// choice: nothing disappears because a capture origin cannot be known.
  static func restored(from value: LibraryVisibility?) -> Self {
    value ?? .visible
  }
}
