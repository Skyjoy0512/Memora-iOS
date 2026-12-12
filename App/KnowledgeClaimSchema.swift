import Foundation

/// The strict shape a Level 2 model has to return. Nothing here is trusted:
/// identifiers are resolved against the stored original, quotes are checked,
/// people are limited to the record's participants, and the subject key is
/// derived locally so a model cannot merge two different subjects by declaring
/// them the same.
struct KnowledgeClaimDocument: Codable, Sendable {
  var claims: [KnowledgeClaim]
}

struct KnowledgeClaim: Codable, Sendable {
  var kind: String
  var subject: String
  var value: String
  var status: String?
  /// A verbatim sentence from the original. The parser checks it.
  var quote: String?
  var segmentID: String?
  var page: Int?
  var relatedPersonIDs: [String]?
  var change: KnowledgeClaimChange?
  /// The model's own estimate. Kept in the schema for diagnostics; it never
  /// decides whether a claim is current or confirmed.
  var confidence: Double?

  enum CodingKeys: String, CodingKey {
    case kind, subject, value, status, quote, segmentID, page
    case relatedPersonIDs = "related_person_ids"
    case change, confidence
  }
}

struct KnowledgeClaimChange: Codable, Sendable {
  /// `supersedes`, `contradicts` or `resolves`.
  var relation: String?
  var previousValue: String?
  var reason: String?

  enum CodingKeys: String, CodingKey {
    case relation
    case previousValue = "previous_value"
    case reason
  }
}

/// Reads the model's JSON without letting a malformed document interrupt the
/// local extraction. A trailing code fence or a short sentence around the JSON
/// is tolerated; anything else returns nil and the caller keeps Level 1 only.
enum KnowledgeClaimParser {
  static let maximumDocumentCharacters = 120_000

  static func parse(_ text: String) -> KnowledgeClaimDocument? {
    guard text.count <= maximumDocumentCharacters else { return nil }
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let start = trimmed.firstIndex(of: "{"),
          let end = trimmed.lastIndex(of: "}"), start < end else { return nil }
    let json = String(trimmed[start...end])
    guard let data = json.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(KnowledgeClaimDocument.self, from: data)
  }
}
