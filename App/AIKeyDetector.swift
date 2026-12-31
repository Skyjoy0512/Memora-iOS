import Foundation

/// Which company issued a pasted key, read from its first letters on the
/// device. A key is never tried against several companies to find out: that
/// would hand a secret to companies the person never chose.
enum AIKeyDetector {
  enum Match: Equatable, Sendable {
    case known(LLMProvider)
    /// The first letters fit more than one company, so the person chooses.
    case ambiguous([LLMProvider])
    /// The first letters fit none of them.
    case unknown
  }

  /// Longer beginnings come first: every one of them also starts with "sk-".
  private static let prefixes: [(String, LLMProvider)] = [
    ("oc_sk_", .openCode),
    ("sk-ant-", .anthropic),
    ("sk-or-", .openRouter),
    ("sk-proj-", .openAI),
    ("sk-svcacct-", .openAI),
    ("sk-admin-", .openAI),
    ("AIza", .google),
    ("AQ.", .google),
    ("xai-", .xAI)
  ]

  static func match(_ text: String) -> Match {
    let key = clean(text)
    if let found = prefixes.first(where: { key.hasPrefix($0.0) }) { return .known(found.1) }
    if key.hasPrefix("sk-") { return .ambiguous([.openAI, .deepSeek, .moonshot, .qwen]) }
    return .unknown
  }

  /// Keys arrive with line breaks, spaces or quotation marks from mail and
  /// notes, which every service would reject as a wrong key.
  static func clean(_ text: String) -> String {
    var key = text.components(separatedBy: .whitespacesAndNewlines).joined()
    if key.lowercased().hasPrefix("bearer") { key = String(key.dropFirst("bearer".count)) }
    return key.trimmingCharacters(in: CharacterSet(charactersIn: "\"'`「」“”"))
  }

  /// Whether the text could be a key at all, before anything is sent.
  static func looksLikeKey(_ text: String) -> Bool {
    let key = clean(text)
    return key.count >= 16 && key.count <= 512
      && key.unicodeScalars.allSatisfy { $0.isASCII && $0.value > 32 && $0.value != 127 }
  }
}
