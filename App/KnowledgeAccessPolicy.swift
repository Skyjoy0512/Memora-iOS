import Foundation

/// Knowledge inherits the permissions of every original it was derived from.
/// A claim supported by one general record and one restricted record is
/// restricted; removing the restricted citation is not a way around that.
enum KnowledgeAccessPolicy {
  /// `privacy` resolves a stored original to its current privacy. A missing
  /// original returns nil. For a purpose that leaves the device, one missing
  /// original denies the whole item: a claim is not allowed to travel on the
  /// strength of the citations that happen to resolve.
  static func allows(_ item: KnowledgeItem, resolvedEvidence: [KnowledgeEvidence?],
                     purpose: RecordAccessPolicy.Purpose,
                     privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> Bool {
    guard item.reviewState != .rejected else { return false }
    if purpose == .onDeviceAI { return true }
    guard !resolvedEvidence.isEmpty, resolvedEvidence.allSatisfy({ $0 != nil }) else { return false }
    for case let evidence? in resolvedEvidence {
      guard let recordPrivacy = privacy(evidence),
            RecordAccessPolicy.allows(recordPrivacy, purpose: purpose) else { return false }
    }
    return true
  }

  /// The same rule for evidence whose rows are known to be present.
  static func allows(_ item: KnowledgeItem, evidence: [KnowledgeEvidence],
                     purpose: RecordAccessPolicy.Purpose,
                     privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> Bool {
    guard item.reviewState != .rejected else { return false }
    if purpose == .onDeviceAI { return true }
    guard !evidence.isEmpty else { return false }
    for source in evidence {
      guard let recordPrivacy = privacy(source),
            RecordAccessPolicy.allows(recordPrivacy, purpose: purpose) else { return false }
    }
    return true
  }

  /// The subset of items readable for one purpose inside one scope. Used before
  /// a folder summary, a brief or an agent answer is composed, so restricted
  /// evidence never reaches it. A scope filters by the originals it holds; the
  /// workspace check keeps a personal item out of a team request and the other
  /// way round.
  static func readable(_ items: [KnowledgeItem], snapshot: KnowledgeSnapshot,
                       scope: KnowledgeScope? = nil,
                       purpose: RecordAccessPolicy.Purpose,
                       workspaceID: String? = nil,
                       privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> [KnowledgeItem] {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for evidence in snapshot.evidence { evidenceByID[evidence.id] = evidence }
    return items.filter { item in
      guard item.workspaceID == workspaceID else { return false }
      if let scope, !scope.allows(item) { return false }
      // `map`, not `compactMap`: a missing row must stay visible to the policy
      // so it can deny the item instead of silently shrinking the evidence set.
      let resolved = item.evidenceIDs.map { evidenceByID[$0] }
      return allows(item, resolvedEvidence: resolved, purpose: purpose, privacy: privacy)
    }
  }

  /// True only when every evidence row of the item still resolves and every
  /// original still allows the purpose. Used immediately before an external
  /// request, after the context was assembled.
  static func stillAllows(_ item: KnowledgeItem, snapshot: KnowledgeSnapshot,
                          scope: KnowledgeScope? = nil,
                          purpose: RecordAccessPolicy.Purpose,
                          workspaceID: String?,
                          privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> Bool {
    readable([item], snapshot: snapshot, scope: scope, purpose: purpose,
             workspaceID: workspaceID, privacy: privacy).count == 1
  }
}
