import Foundation

/// One assertion proposed by an extractor, before it meets the knowledge that
/// already exists. A candidate already carries verified evidence.
struct KnowledgeCandidate: Equatable, Sendable {
  /// A semantic link the extractor found: a changed value, a contradiction or
  /// an answer to an earlier question. The previous value is a quote the
  /// reconciler can match; the reason is shown beside the change.
  struct Change: Equatable, Sendable {
    var relation: KnowledgeChangeRelation
    var previousValue: String?
    var reason: String?
  }

  var kind: KnowledgeKind
  /// A stable identity for the topic. Two meetings that discuss the same budget
  /// share it; two unrelated projects that both say 予算 do not, because the
  /// caller only compares candidates within one scope.
  var subjectKey: String
  var subject: String
  var value: String
  var status: KnowledgeStatus
  var origin: KnowledgeOrigin
  var effectiveAt: Date
  var evidence: [KnowledgeEvidence]
  var relatedPersonIDs: [UUID] = []
  var relatedTaskIDs: [UUID] = []
  var change: Change? = nil

  var normalizedValue: String {
    KnowledgeEvidenceRule.normalized(value).lowercased()
  }

  var sourceIDs: [UUID] {
    var seen: Set<UUID> = []
    return evidence.map(\.sourceID).filter { seen.insert($0).inserted }
  }
}

/// Identity for a knowledge topic. Unlike a meeting title, numbers are part of
/// the subject: 予算500万 and 予算800万 must not compare equal.
enum KnowledgeSubjectKey {
  static func normalized(_ text: String) -> String {
    let ignored = CharacterSet.whitespacesAndNewlines.union(.punctuationCharacters)
    return String(String.UnicodeScalarView(text.lowercased().unicodeScalars.filter { !ignored.contains($0) }))
  }
}

/// How a semantic extractor says a new claim meets an existing one. It is a
/// hint for the reconciler, not a decision: the reconciler still needs the
/// named previous value to resolve to one item in scope.
enum KnowledgeChangeRelation: String, Codable, Sendable {
  case supersedes
  case contradicts
  case resolves
}
