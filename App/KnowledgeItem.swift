import Foundation

/// One assertion Memora derived from the records. The original stays in its own
/// store; this item holds only the extracted meaning, the state of that meaning
/// and pointers to the evidence that supports it.
struct KnowledgeItem: Identifiable, Hashable, Codable, Sendable {
  var id: UUID
  var kind: KnowledgeKind
  /// Internal identity for the topic. Two occurrences of the same budget share
  /// it; it is never shown to the person.
  var subjectKey: String?
  /// What the assertion is about. Used to recognise the same subject in a
  /// later meeting; the extractor never merges two different subjects on its
  /// own.
  var subject: String
  var currentValue: String
  var status: KnowledgeStatus
  var reviewState: KnowledgeReviewState
  var origin: KnowledgeOrigin
  var createdAt: Date
  var updatedAt: Date
  /// When the assertion took effect in the work, not when it was extracted.
  var effectiveAt: Date
  var evidenceIDs: [UUID]
  var eventIDs: [UUID]
  var relatedPersonIDs: [UUID]
  var relatedTaskIDs: [UUID]
  /// The originals this item was derived from, used for scope and invalidation.
  var sourceIDs: [UUID]
  var workspaceID: String?
  var revision: Int

  init(id: UUID = UUID(), kind: KnowledgeKind, subjectKey: String? = nil, subject: String, currentValue: String,
       status: KnowledgeStatus, reviewState: KnowledgeReviewState = .unreviewed,
       origin: KnowledgeOrigin, createdAt: Date = .now, updatedAt: Date = .now,
       effectiveAt: Date, evidenceIDs: [UUID] = [], eventIDs: [UUID] = [],
       relatedPersonIDs: [UUID] = [], relatedTaskIDs: [UUID] = [], sourceIDs: [UUID],
       workspaceID: String? = nil, revision: Int = 1) {
    self.id = id
    self.kind = kind
    self.subjectKey = subjectKey
    self.subject = subject
    self.currentValue = currentValue
    self.status = status
    self.reviewState = reviewState
    self.origin = origin
    self.createdAt = createdAt
    self.updatedAt = updatedAt
    self.effectiveAt = effectiveAt
    self.evidenceIDs = evidenceIDs
    self.eventIDs = eventIDs
    self.relatedPersonIDs = relatedPersonIDs
    self.relatedTaskIDs = relatedTaskIDs
    self.sourceIDs = sourceIDs
    self.workspaceID = workspaceID
    self.revision = revision
  }

  static let maximumValueLength = 8_000
  static let maximumSubjectLength = 300

  /// A decoded or imported item is kept only when it can be shown and traced.
  /// Missing evidence is allowed only for a person's own entry.
  func validated() -> Self? {
    var result = self
    result.subjectKey = subjectKey?.trimmingCharacters(in: .whitespacesAndNewlines)
    result.subject = subject.trimmingCharacters(in: .whitespacesAndNewlines)
    result.currentValue = currentValue.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !result.subject.isEmpty, result.subject.count <= Self.maximumSubjectLength,
          !result.currentValue.isEmpty, result.currentValue.count <= Self.maximumValueLength else { return nil }
    result.evidenceIDs = Self.unique(evidenceIDs)
    result.eventIDs = Self.unique(eventIDs)
    result.relatedPersonIDs = Self.unique(relatedPersonIDs)
    result.relatedTaskIDs = Self.unique(relatedTaskIDs)
    result.sourceIDs = Self.unique(sourceIDs)
    if result.origin != .userEdit, result.evidenceIDs.isEmpty { return nil }
    guard result.revision >= 1 else { return nil }
    return result
  }

  /// A person's correction is authoritative: later automatic passes may suggest
  /// a change but never silently replace it.
  var isProtectedFromAutomaticRewrite: Bool {
    reviewState == .confirmed || origin.isUserAuthored
  }

  var isCurrent: Bool { status.isCurrent && reviewState != .rejected }

  /// A proposal is readable and reviewable, but it is not a confirmed value.
  var isProposal: Bool { status == .proposed && reviewState != .rejected }

  /// Only an active decision or commitment is presented as what the work has
  /// decided. A proposed, disputed or open item is not.
  var isEffectiveDecision: Bool {
    (kind == .decision || kind == .commitment)
      && status == .active && reviewState != .rejected
  }

  var isOpenQuestion: Bool {
    kind == .openQuestion && status == .unresolved && reviewState != .rejected
  }

  /// A current item the person has not looked at yet. The status still says
  /// what kind of review it needs.
  var needsReview: Bool { isCurrent && reviewState == .unreviewed }

  private static func unique(_ ids: [UUID]) -> [UUID] {
    var seen: Set<UUID> = []
    return ids.filter { seen.insert($0).inserted }
  }
}
