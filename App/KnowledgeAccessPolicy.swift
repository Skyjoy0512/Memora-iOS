import Foundation

/// Knowledge inherits the permissions of every original it was derived from.
/// A claim supported by one general record and one restricted record is
/// restricted; removing the restricted citation is not a way around that.
enum KnowledgeAccessPolicy {
  /// `privacy` resolves a stored original to its current privacy. A missing
  /// original returns nil, which denies every purpose: an item whose evidence
  /// cannot be read is not allowed to travel.
  static func allows(_ item: KnowledgeItem, evidence: [KnowledgeEvidence],
                     purpose: RecordAccessPolicy.Purpose,
                     privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> Bool {
    if purpose == .onDeviceAI {
      return item.reviewState != .rejected
    }
    guard item.reviewState != .rejected, !evidence.isEmpty else { return false }
    for source in evidence {
      guard let recordPrivacy = privacy(source),
            RecordAccessPolicy.allows(recordPrivacy, purpose: purpose) else { return false }
    }
    return true
  }

  /// The subset of items readable for one purpose. Used before a folder summary
  /// or an agent answer is composed, so restricted evidence never reaches it.
  static func readable(_ items: [KnowledgeItem], snapshot: KnowledgeSnapshot,
                       purpose: RecordAccessPolicy.Purpose,
                       privacy: (KnowledgeEvidence) -> RecordPrivacy?) -> [KnowledgeItem] {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for evidence in snapshot.evidence { evidenceByID[evidence.id] = evidence }
    return items.filter { item in
      let resolved = item.evidenceIDs.compactMap { evidenceByID[$0] }
      return allows(item, evidence: resolved, purpose: purpose, privacy: privacy)
    }
  }
}
