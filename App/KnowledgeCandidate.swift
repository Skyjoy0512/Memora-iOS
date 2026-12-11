import Foundation

/// One assertion proposed by an extractor, before it meets the knowledge that
/// already exists. A candidate already carries verified evidence.
struct KnowledgeCandidate: Equatable, Sendable {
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
