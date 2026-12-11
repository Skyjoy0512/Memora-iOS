import Foundation

/// How two knowledge items relate. A relationship is a claim too, so it carries
/// its own evidence and review state rather than being treated as a fact.
struct KnowledgeRelationship: Identifiable, Hashable, Codable, Sendable {
  var id: UUID
  var fromID: UUID
  var toID: UUID
  var relationshipType: KnowledgeRelationshipType
  var evidenceIDs: [UUID]
  var reviewState: KnowledgeReviewState

  init(id: UUID = UUID(), fromID: UUID, toID: UUID,
       relationshipType: KnowledgeRelationshipType,
       evidenceIDs: [UUID] = [], reviewState: KnowledgeReviewState = .unreviewed) {
    self.id = id
    self.fromID = fromID
    self.toID = toID
    self.relationshipType = relationshipType
    self.evidenceIDs = evidenceIDs
    self.reviewState = reviewState
  }

  var isValid: Bool {
    fromID != toID && !(relationshipType.requiresEvidence && evidenceIDs.isEmpty)
  }
}

enum KnowledgeRelationshipType: String, Codable, CaseIterable, Sendable {
  case relatedTo
  case dependsOn
  case supersedes
  case contradicts
  case resolves
  case supports
  case assignedTo

  /// A relationship that changes what the app shows is only kept when it can be
  /// traced. A plain "related" suggestion may be confirmed later.
  var requiresEvidence: Bool {
    switch self {
    case .dependsOn, .supersedes, .contradicts, .resolves, .assignedTo: true
    case .relatedTo, .supports: false
    }
  }

  var label: String {
    switch self {
    case .relatedTo: "関連"
    case .dependsOn: "依存"
    case .supersedes: "更新"
    case .contradicts: "矛盾"
    case .resolves: "解決"
    case .supports: "根拠"
    case .assignedTo: "担当"
    }
  }
}
