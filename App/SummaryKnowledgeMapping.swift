import Foundation

/// How a summary's structured knowledge maps into the shared knowledge enums.
/// Meeting and source extraction both use this, so the same category cannot
/// become a decision in one producer and a fact in the other.
enum SummaryKnowledgeMapping {
  static func kind(for category: SummaryKnowledge.Category) -> KnowledgeKind? {
    switch category {
    case .decision, .agreement: .decision
    case .proposal, .alternative: .proposal
    case .openQuestion, .disagreement: .openQuestion
    case .issue: .issue
    case .risk: .risk
    case .constraint, .dependency: .constraint
    case .rejectedOption: .proposal
    case .keyFact, .number, .date, .overview, .background, .purpose, .rationale, .entity: .fact
    // Actions, owners and due dates belong to tasks; duplicating them here
    // would create a second task list.
    case .action, .owner, .due: nil
    }
  }

  static func status(for status: SummaryKnowledge.Status) -> KnowledgeStatus? {
    switch status {
    case .confirmed: .active
    case .proposed: .proposed
    case .pending: .unresolved
    case .uncertain: .disputed
    case .notMentioned, .notApplicable: nil
    }
  }

  /// A fact that names a topic shares its identity by topic, so a later record
  /// can propose a change. A fact without a topic is keyed by its own words and
  /// is never merged automatically.
  static func subjectKey(kind: KnowledgeKind, topic: String?, value: String) -> String {
    if let topic, !KnowledgeSubjectKey.normalized(topic).isEmpty {
      return "topic:" + KnowledgeSubjectKey.normalized(topic) + ":" + kind.rawValue
    }
    return kind.rawValue + ":" + KnowledgeSubjectKey.normalized(value)
  }
}
