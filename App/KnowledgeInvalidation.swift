import Foundation

/// Re-evaluates derived knowledge when an original changes or disappears.
/// Moving a record between folders, renaming it or changing a summary that did
/// not alter the revision never reaches this code.
enum KnowledgeInvalidation {
  struct Plan: Equatable {
    var updatedItems: [KnowledgeItem] = []
    var events: [KnowledgeEvent] = []
    var removedItemIDs: [UUID] = []
    var removedEvidenceIDs: [UUID] = []
    var removedEventIDs: [UUID] = []
    var removedRelationshipIDs: [UUID] = []
    var removedJobKeys: [String] = []
  }

  /// The original was edited. Items that cite an older revision are marked
  /// disputed, not deleted: the history stays, but they stop looking current
  /// until the re-extraction catches up.
  static func sourceChanged(sourceID: UUID, currentRevision: String,
                            snapshot: KnowledgeSnapshot, now: Date = .now) -> Plan {
    var plan = Plan()
    var seen: Set<UUID> = []
    for item in snapshot.items where item.sourceIDs.contains(sourceID) && item.isCurrent {
      let evidence = snapshot.evidence.filter { item.evidenceIDs.contains($0.id) && $0.sourceID == sourceID }
      guard !evidence.isEmpty,
            evidence.contains(where: { $0.sourceRevision != currentRevision }) else { continue }
      guard seen.insert(item.id).inserted else { continue }
      var updated = item
      updated.status = .disputed
      updated.updatedAt = now
      updated.revision += 1
      let event = KnowledgeEvent(
        knowledgeItemID: item.id, eventType: .contradicted,
        previousValue: item.currentValue, newValue: nil,
        effectiveAt: now, observedAt: now, evidenceIDs: evidence.map(\.id),
        origin: .sourceExtraction, sourceRevision: currentRevision)
      updated.eventIDs.append(event.id)
      plan.events.append(event)
      plan.updatedItems.append(updated)
    }
    return plan
  }

  /// The original was deleted. An item supported only by it is removed; an item
  /// with other evidence keeps the remaining evidence. A person's own entry is
  /// kept even when its last citation is gone, because the person asserted it.
  static func sourceDeleted(sourceID: UUID, snapshot: KnowledgeSnapshot, now: Date = .now) -> Plan {
    var plan = Plan()
    // A request for a record that no longer exists is cancelled with it; it must
    // not be retried after a relaunch.
    plan.removedJobKeys = snapshot.jobs.filter { $0.sourceID == sourceID }.map(\.key)
    let evidenceFromSource = snapshot.evidence.filter { $0.sourceID == sourceID }
    plan.removedEvidenceIDs = evidenceFromSource.map(\.id)
    let evidenceIDs = Set(evidenceFromSource.map(\.id))
    for item in snapshot.items where item.sourceIDs.contains(sourceID) {
      guard item.evidenceIDs.contains(where: { evidenceIDs.contains($0) }) else { continue }
      var remaining = item.evidenceIDs.filter { !evidenceIDs.contains($0) }
      if remaining.isEmpty, item.origin != .userEdit {
        plan.removedItemIDs.append(item.id)
        plan.removedEvidenceIDs.append(contentsOf: item.evidenceIDs)
        plan.removedEventIDs.append(contentsOf: snapshot.events.filter { $0.knowledgeItemID == item.id }.map(\.id))
        plan.removedRelationshipIDs.append(contentsOf: snapshot.relationships.filter {
          $0.fromID == item.id || $0.toID == item.id
        }.map(\.id))
        continue
      }
      var updated = item
      updated.evidenceIDs = remaining
      updated.sourceIDs = updated.sourceIDs.filter { $0 != sourceID }
      if updated.sourceIDs.isEmpty, item.origin != .userEdit {
        plan.removedItemIDs.append(item.id)
        plan.removedEvidenceIDs.append(contentsOf: updated.evidenceIDs)
        plan.removedEventIDs.append(contentsOf: snapshot.events.filter { $0.knowledgeItemID == item.id }.map(\.id))
        plan.removedRelationshipIDs.append(contentsOf: snapshot.relationships.filter {
          $0.fromID == item.id || $0.toID == item.id
        }.map(\.id))
        continue
      }
      if updated.sourceIDs.isEmpty, item.origin == .userEdit {
        remaining = []
        updated.evidenceIDs = []
      }
      updated.updatedAt = now
      updated.revision += 1
      let event = KnowledgeEvent(
        knowledgeItemID: item.id, eventType: .updated,
        previousValue: item.currentValue, newValue: item.currentValue,
        effectiveAt: now, observedAt: now, evidenceIDs: updated.evidenceIDs,
        origin: .userEdit, reviewState: item.reviewState)
      updated.eventIDs.append(event.id)
      plan.events.append(event)
      plan.updatedItems.append(updated)
    }
    var seenEvidence: Set<UUID> = []
    plan.removedEvidenceIDs = plan.removedEvidenceIDs.filter { seenEvidence.insert($0).inserted }
    return plan
  }
}
