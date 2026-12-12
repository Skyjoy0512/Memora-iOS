import Foundation

/// What changed about an item, when and on what evidence. The previous value is
/// kept rather than overwritten, so the timeline and the decision ledger show
/// the whole path rather than only the latest answer.
struct KnowledgeEvent: Identifiable, Hashable, Codable, Sendable {
  var id: UUID
  var knowledgeItemID: UUID
  var eventType: KnowledgeEventType
  var previousValue: String?
  var newValue: String?
  var effectiveAt: Date
  var observedAt: Date
  var evidenceIDs: [UUID]
  var origin: KnowledgeOrigin
  var reviewState: KnowledgeReviewState
  var sourceRevision: String?
  var revision: Int
  /// Why the value moved, when the original said so.
  var reason: String?

  init(id: UUID = UUID(), knowledgeItemID: UUID, eventType: KnowledgeEventType,
       previousValue: String? = nil, newValue: String? = nil,
       effectiveAt: Date, observedAt: Date = .now, evidenceIDs: [UUID] = [],
       origin: KnowledgeOrigin, reviewState: KnowledgeReviewState = .unreviewed,
       sourceRevision: String? = nil, revision: Int = 1, reason: String? = nil) {
    self.id = id
    self.knowledgeItemID = knowledgeItemID
    self.eventType = eventType
    self.previousValue = previousValue
    self.newValue = newValue
    self.effectiveAt = effectiveAt
    self.observedAt = observedAt
    self.evidenceIDs = evidenceIDs
    self.origin = origin
    self.reviewState = reviewState
    self.sourceRevision = sourceRevision
    self.revision = revision
    self.reason = reason
  }

  var isValid: Bool {
    guard revision >= 1 else { return false }
    if let newValue, newValue.count > KnowledgeItem.maximumValueLength { return false }
    if let previousValue, previousValue.count > KnowledgeItem.maximumValueLength { return false }
    if origin == .userEdit { return true }
    // A state change made by the app (a changed original, a review decision)
    // describes what happened rather than asserting new content.
    switch eventType {
    case .reviewed, .rejected, .restored, .updated, .withdrawn, .contradicted, .resolved, .reopened:
      return true
    case .proposed, .established, .reaffirmed, .corrected:
      return !evidenceIDs.isEmpty
    }
  }
}

enum KnowledgeEventType: String, Codable, CaseIterable, Sendable {
  case proposed
  case established
  case updated
  case reaffirmed
  case contradicted
  case resolved
  case reopened
  case withdrawn
  case corrected
  case reviewed
  case rejected
  case restored

  var label: String {
    switch self {
    case .proposed: "提案"
    case .established: "決定"
    case .updated: "変更"
    case .reaffirmed: "再確認"
    case .contradicted: "矛盾の候補"
    case .resolved: "解決"
    case .reopened: "再オープン"
    case .withdrawn: "撤回"
    case .corrected: "修正"
    case .reviewed: "確認"
    case .rejected: "却下"
    case .restored: "候補に戻す"
    }
  }

  /// A change that needs the person's attention before it becomes the current
  /// answer.
  var needsReview: Bool {
    switch self {
    case .contradicted, .updated, .withdrawn, .reopened, .proposed, .restored: true
    case .established, .reaffirmed, .resolved, .corrected, .reviewed, .rejected: false
    }
  }
}
