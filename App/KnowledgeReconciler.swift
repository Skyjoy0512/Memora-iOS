import Foundation

/// Compares new assertions with what is already known. The important rule is
/// that an automatic pass never makes a new statement current by itself: a
/// changed value becomes a proposal linked to the old one, and only a person's
/// confirmation supersedes it. A rejection is remembered so the same candidate
/// is not offered again unchanged.
enum KnowledgeReconciler {
  struct Plan: Equatable {
    var items: [KnowledgeItem] = []
    var evidence: [KnowledgeEvidence] = []
    var events: [KnowledgeEvent] = []
    var relationships: [KnowledgeRelationship] = []
    /// Existing items whose state moved (resolved, reopened, superseded).
    var updatedItems: [KnowledgeItem] = []
  }

  /// `existing` must already be limited to the same scope (the same folder or
  /// the same calendar series); the reconciler never widens it.
  static func plan(candidates: [KnowledgeCandidate], existing: [KnowledgeItem],
                   evidence: [KnowledgeEvidence] = [], now: Date = .now,
                   maximumNewItems: Int = 200) -> Plan {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for row in evidence { evidenceByID[row.id] = row }
    var plan = Plan()
    var mutableExisting = existing
    var newItems: [KnowledgeItem] = []

    func appendEvent(_ item: inout KnowledgeItem, _ event: KnowledgeEvent) {
      plan.events.append(event)
      item.eventIDs.append(event.id)
    }

    for candidate in candidates {
      guard newItems.count < maximumNewItems,
            !candidate.subjectKey.isEmpty,
            candidate.value.count <= KnowledgeItem.maximumValueLength,
            candidate.evidence.allSatisfy(\.isWellFormed) else { continue }
      let value = KnowledgeEvidenceRule.normalized(candidate.value)
      var sameSubject = mutableExisting.filter {
        $0.subjectKey == candidate.subjectKey && $0.kind == candidate.kind
      }
      // Level 2 can name the previous value instead of the topic. A quoted
      // previous value that resolves to exactly one current item of the same
      // kind is a safe link; two matches stay ambiguous and are never merged.
      if sameSubject.isEmpty, let previous = candidate.change?.previousValue {
        let normalizedPrevious = KnowledgeEvidenceRule.normalized(previous)
        if normalizedPrevious.count >= 8 {
          let matched = mutableExisting.filter {
            $0.kind == candidate.kind && $0.isCurrent
              && KnowledgeEvidenceRule.normalized($0.currentValue) == normalizedPrevious
          }
          if matched.count == 1 { sameSubject = matched }
        }
      }
      let rejectedSame = sameSubject.contains {
        $0.reviewState == .rejected && KnowledgeEvidenceRule.normalized($0.currentValue) == value
      }
      if rejectedSame { continue }

      let current = sameSubject
        .filter { $0.isCurrent }
        .max { $0.effectiveAt < $1.effectiveAt }

      if let current {
        if KnowledgeEvidenceRule.normalized(current.currentValue) == value {
          // Repeating a known assertion is not a new item. It is recorded as a
          // reaffirmation so a later search can see the topic was raised again.
          if current.status != .unresolved, candidate.kind == .openQuestion {
            continue
          }
          var updated = current
          // A person's confirmed value is never rewritten by an automatic pass.
          // The new meeting may support it again, but the value, its state and
          // the evidence the person saw stay as they are.
          if updated.isProtectedFromAutomaticRewrite {
            updated.evidenceIDs = unique(updated.evidenceIDs + candidate.evidence.map(\.id))
            updated.sourceIDs = unique(updated.sourceIDs + candidate.sourceIDs)
            updated.updatedAt = now
            appendEvent(&updated, KnowledgeEvent(
              knowledgeItemID: updated.id, eventType: .reaffirmed,
              previousValue: updated.currentValue, newValue: updated.currentValue,
              effectiveAt: candidate.effectiveAt, observedAt: now,
              evidenceIDs: candidate.evidence.map(\.id), origin: candidate.origin,
              sourceRevision: candidate.evidence.first?.sourceRevision,
              revision: updated.revision))
            replace(updated, in: &mutableExisting)
            plan.evidence.append(contentsOf: candidate.evidence)
            continue
          }
          // A disputed value recovers when the new revision says the same
          // thing. A proposal stays a proposal: repeating it at another
          // meeting is not the person's confirmation.
          if updated.status == .disputed { updated.status = candidate.status }
          updated.effectiveAt = max(updated.effectiveAt, candidate.effectiveAt)
          // Keep the evidence from other meetings: the item is supported by all
          // of them, and dropping one could relax its privacy. Evidence from a
          // source that has just been re-read is replaced so an older quote is
          // not presented as current.
          let incomingSources = Set(candidate.evidence.map(\.sourceID))
          let retained = updated.evidenceIDs.filter { id in
            guard let row = evidenceByID[id] else { return true }
            return !incomingSources.contains(row.sourceID)
          }
          updated.evidenceIDs = unique(retained + candidate.evidence.map(\.id))
          updated.sourceIDs = unique(updated.sourceIDs + candidate.sourceIDs)
          updated.revision += 1
          updated.updatedAt = now
          appendEvent(&updated, KnowledgeEvent(
            knowledgeItemID: updated.id, eventType: .reaffirmed,
            previousValue: updated.currentValue, newValue: updated.currentValue,
            effectiveAt: candidate.effectiveAt, observedAt: now,
            evidenceIDs: candidate.evidence.map(\.id), origin: candidate.origin,
            sourceRevision: candidate.evidence.first?.sourceRevision,
            revision: updated.revision))
          replace(updated, in: &mutableExisting)
          plan.evidence.append(contentsOf: candidate.evidence)
          continue
        }
        // A meeting imported later may describe an older moment. It must not
        // become a proposal to revert the newer answer; it is kept as history.
        if candidate.effectiveAt < current.effectiveAt {
          var historical = makeItem(candidate, status: .superseded, now: now)
          let event = makeEvent(for: historical, candidate: candidate, now: now)
          historical.eventIDs = [event.id]
          newItems.append(historical)
          plan.evidence.append(contentsOf: candidate.evidence)
          plan.relationships.append(KnowledgeRelationship(
            fromID: current.id, toID: historical.id, relationshipType: .supersedes,
            evidenceIDs: candidate.evidence.map(\.id)))
          plan.events.append(event)
          continue
        }
        // A different value is a proposal, not a replacement.
        var proposal = makeItem(candidate, status: .proposed, now: now)
        proposal.reviewState = .unreviewed
        newItems.append(proposal)
        plan.evidence.append(contentsOf: candidate.evidence)
        let relationship = KnowledgeRelationship(
          fromID: proposal.id, toID: current.id, relationshipType: .supersedes,
          evidenceIDs: candidate.evidence.map(\.id), reviewState: .unreviewed)
        plan.relationships.append(relationship)
        plan.relationships.append(KnowledgeRelationship(
          fromID: current.id, toID: proposal.id, relationshipType: .contradicts,
          evidenceIDs: candidate.evidence.map(\.id), reviewState: .unreviewed))
        let event = KnowledgeEvent(
          knowledgeItemID: proposal.id, eventType: .contradicted,
          previousValue: current.currentValue, newValue: proposal.currentValue,
          effectiveAt: candidate.effectiveAt, observedAt: now,
          evidenceIDs: candidate.evidence.map(\.id), origin: candidate.origin,
          sourceRevision: candidate.evidence.first?.sourceRevision,
          revision: proposal.revision, reason: candidate.change?.reason)
        proposal.eventIDs.append(event.id)
        newItems[newItems.count - 1] = proposal
        plan.events.append(event)
        continue
      }

      // A resolved question raised again is reopened rather than duplicated.
      if candidate.kind == .openQuestion,
         let resolved = sameSubject.filter({ $0.status == .resolved }).max(by: { $0.effectiveAt < $1.effectiveAt }) {
        var updated = resolved
        updated.status = .unresolved
        updated.updatedAt = now
        updated.effectiveAt = candidate.effectiveAt
        updated.revision += 1
        appendEvent(&updated, KnowledgeEvent(
          knowledgeItemID: updated.id, eventType: .reopened,
          previousValue: resolved.currentValue, newValue: candidate.value,
          effectiveAt: candidate.effectiveAt, observedAt: now,
          evidenceIDs: candidate.evidence.map(\.id), origin: candidate.origin,
          sourceRevision: candidate.evidence.first?.sourceRevision,
          revision: updated.revision))
        replace(updated, in: &mutableExisting)
        plan.evidence.append(contentsOf: candidate.evidence)
        continue
      }

      // A statement that answers an open question in the same scope resolves
      // it when the extractor names the question verbatim, or when the answer
      // literally contains it.
      if candidate.kind != .openQuestion {
        let named = candidate.change?.relation == .resolves
          ? candidate.change?.previousValue.map(KnowledgeEvidenceRule.normalized) : nil
        let semantic = named.flatMap { target -> KnowledgeItem? in
          guard target.count >= 8 else { return nil }
          let matched = mutableExisting.filter {
            $0.kind == .openQuestion && $0.isCurrent && $0.status == .unresolved
              && !$0.isProtectedFromAutomaticRewrite
              && KnowledgeEvidenceRule.normalized($0.currentValue) == target
          }
          return matched.count == 1 ? matched[0] : nil
        }
        let question = semantic ?? mutableExisting.first { item in
          item.kind == .openQuestion && item.isCurrent && item.status == .unresolved
            && !item.isProtectedFromAutomaticRewrite
            && item.currentValue.count >= 8
            && KnowledgeEvidenceRule.normalized(candidate.value).localizedStandardContains(
              KnowledgeEvidenceRule.normalized(item.currentValue))
        }
        if let question {
          var updated = question
          updated.status = .resolved
          updated.updatedAt = now
          updated.revision += 1
          appendEvent(&updated, KnowledgeEvent(
            knowledgeItemID: updated.id, eventType: .resolved,
            previousValue: question.currentValue, newValue: candidate.value,
            effectiveAt: candidate.effectiveAt, observedAt: now,
            evidenceIDs: candidate.evidence.map(\.id), origin: candidate.origin,
            sourceRevision: candidate.evidence.first?.sourceRevision,
            revision: updated.revision, reason: candidate.change?.reason))
          replace(updated, in: &mutableExisting)
          var item = makeItem(candidate, status: candidate.status, now: now)
          let event = makeEvent(for: item, candidate: candidate, now: now)
          item.eventIDs.append(event.id)
          newItems.append(item)
          plan.evidence.append(contentsOf: candidate.evidence)
          plan.relationships.append(KnowledgeRelationship(
            fromID: item.id, toID: question.id, relationshipType: .resolves,
            evidenceIDs: candidate.evidence.map(\.id)))
          plan.events.append(event)
          continue
        }
      }

      var item = makeItem(candidate, status: candidate.status, now: now)
      let event = makeEvent(for: item, candidate: candidate, now: now)
      item.eventIDs = [event.id]
      newItems.append(item)
      plan.evidence.append(contentsOf: candidate.evidence)
      plan.events.append(event)
    }
    plan.items = newItems
    plan.updatedItems = mutableExisting.filter { updated in
      existing.contains { $0.id == updated.id && $0 != updated }
    }
    return plan
  }

  /// Marks a person's confirmation. A proposal that supersedes a current item
  /// moves that older item out of the current answer in the same transaction.
  static func confirm(itemID: UUID, in snapshot: KnowledgeSnapshot, now: Date = .now) -> Plan {
    guard var item = snapshot.item(itemID), item.status.canBeConfirmed else { return Plan() }
    var plan = Plan()

    // A proposal that has been overtaken by a newer effective value is not a
    // way to roll that value back. It is closed as withdrawn and the newer item
    // is left untouched.
    if item.isProposal || item.status == .disputed,
       let newer = snapshot.items.filter({ other in
         other.id != item.id && other.isCurrent && !other.isProposal
           && other.kind == item.kind && other.subjectKey == item.subjectKey
           && other.effectiveAt > item.effectiveAt
       }).max(by: { $0.effectiveAt < $1.effectiveAt }) {
      item.status = .withdrawn
      item.updatedAt = now
      item.revision += 1
      let event = KnowledgeEvent(
        knowledgeItemID: item.id, eventType: .withdrawn,
        previousValue: item.currentValue, newValue: newer.currentValue,
        effectiveAt: now, observedAt: now, evidenceIDs: item.evidenceIDs,
        origin: .userEdit, reviewState: .confirmed, reason: "新しい確定情報がすでにあります")
      item.eventIDs.append(event.id)
      plan.events.append(event)
      plan.updatedItems = [item]
      return plan
    }

    item.reviewState = .confirmed
    if item.status == .proposed || item.status == .disputed {
      item.status = .active
    }
    item.updatedAt = now
    item.revision += 1
    let confirmation = KnowledgeEvent(
      knowledgeItemID: item.id, eventType: .reviewed, previousValue: item.currentValue,
      newValue: item.currentValue, effectiveAt: now, observedAt: now,
      evidenceIDs: item.evidenceIDs, origin: .userEdit, reviewState: .confirmed)
    item.eventIDs.append(confirmation.id)
    plan.events.append(confirmation)

    let superseded = snapshot.relationships.filter {
      $0.fromID == item.id && $0.relationshipType == .supersedes && $0.reviewState != .rejected
    }
    for relationship in superseded {
      guard var old = snapshot.item(relationship.toID), old.isCurrent else { continue }
      old.status = .superseded
      old.updatedAt = now
      old.revision += 1
      let event = KnowledgeEvent(
        knowledgeItemID: old.id, eventType: .updated,
        previousValue: old.currentValue, newValue: item.currentValue,
        effectiveAt: item.effectiveAt, observedAt: now,
        evidenceIDs: relationship.evidenceIDs, origin: .userEdit, reviewState: .confirmed)
      old.eventIDs.append(event.id)
      plan.events.append(event)
      plan.updatedItems.append(old)
    }
    plan.updatedItems.append(item)
    return plan
  }

  /// A rejection is kept so the same candidate is not offered again unchanged.
  static func reject(itemID: UUID, in snapshot: KnowledgeSnapshot, now: Date = .now) -> Plan {
    guard var item = snapshot.item(itemID), item.reviewState == .unreviewed else { return Plan() }
    var plan = Plan()
    item.reviewState = .rejected
    item.updatedAt = now
    item.revision += 1
    let event = KnowledgeEvent(
      knowledgeItemID: item.id, eventType: .rejected, previousValue: item.currentValue,
      newValue: nil, effectiveAt: now, observedAt: now, evidenceIDs: item.evidenceIDs,
      origin: .userEdit, reviewState: .rejected)
    item.eventIDs.append(event.id)
    plan.events.append(event)
    plan.updatedItems = [item]
    return plan
  }

  /// A rejection is kept, but it is not a one-way door. Restoring puts the
  /// candidate back in front of the person without changing its value; the
  /// stored rejection memory is what stops an automatic pass from offering it
  /// again by itself.
  static func restoreRejected(itemID: UUID, in snapshot: KnowledgeSnapshot,
                              now: Date = .now) -> Plan {
    guard var item = snapshot.item(itemID), item.reviewState == .rejected else { return Plan() }
    var plan = Plan()
    item.reviewState = .unreviewed
    item.updatedAt = now
    item.revision += 1
    let event = KnowledgeEvent(
      knowledgeItemID: item.id, eventType: .restored,
      previousValue: item.currentValue, newValue: item.currentValue,
      effectiveAt: now, observedAt: now, evidenceIDs: item.evidenceIDs,
      origin: .userEdit, reviewState: .unreviewed, revision: item.revision)
    item.eventIDs.append(event.id)
    plan.events.append(event)
    plan.updatedItems = [item]
    return plan
  }

  /// A person's correction. The item keeps its history and becomes protected
  /// from later automatic rewrites.
  static func correct(itemID: UUID, value: String, subject: String?, in snapshot: KnowledgeSnapshot,
                      now: Date = .now) -> Plan {
    let corrected = KnowledgeEvidenceRule.normalized(value)
    guard var item = snapshot.item(itemID), !corrected.isEmpty,
          corrected.count <= KnowledgeItem.maximumValueLength else { return Plan() }
    var plan = Plan()
    item.currentValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if let subject, !subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      item.subject = String(subject.trimmingCharacters(in: .whitespacesAndNewlines)
        .prefix(KnowledgeItem.maximumSubjectLength))
    }
    item.origin = .userEdit
    item.reviewState = .confirmed
    if item.status == .proposed || item.status == .disputed {
      item.status = .active
    }
    item.updatedAt = now
    item.revision += 1
    let event = KnowledgeEvent(
      knowledgeItemID: item.id, eventType: .corrected, previousValue: snapshot.item(itemID)?.currentValue,
      newValue: item.currentValue, effectiveAt: now, observedAt: now,
      evidenceIDs: item.evidenceIDs, origin: .userEdit, reviewState: .confirmed)
    item.eventIDs.append(event.id)
    plan.events.append(event)
    plan.updatedItems = [item]
    return plan
  }

  private static func makeItem(_ candidate: KnowledgeCandidate, status: KnowledgeStatus, now: Date) -> KnowledgeItem {
    KnowledgeItem(
      kind: candidate.kind,
      subjectKey: candidate.subjectKey,
      subject: candidate.subject,
      currentValue: candidate.value,
      status: status,
      reviewState: .unreviewed,
      origin: candidate.origin,
      createdAt: now,
      updatedAt: now,
      effectiveAt: candidate.effectiveAt,
      evidenceIDs: candidate.evidence.map(\.id),
      relatedPersonIDs: candidate.relatedPersonIDs,
      relatedTaskIDs: candidate.relatedTaskIDs,
      sourceIDs: candidate.sourceIDs)
  }

  private static func makeEvent(for item: KnowledgeItem, candidate: KnowledgeCandidate, now: Date) -> KnowledgeEvent {
    KnowledgeEvent(
      knowledgeItemID: item.id,
      eventType: item.status == .proposed ? .proposed : .established,
      newValue: item.currentValue,
      effectiveAt: candidate.effectiveAt,
      observedAt: now,
      evidenceIDs: candidate.evidence.map(\.id),
      origin: candidate.origin,
      sourceRevision: candidate.evidence.first?.sourceRevision,
      revision: item.revision,
      reason: candidate.change?.reason)
  }

  private static func replace(_ item: KnowledgeItem, in items: inout [KnowledgeItem]) {
    if let index = items.firstIndex(where: { $0.id == item.id }) {
      items[index] = item
    } else {
      items.append(item)
    }
  }

  private static func unique(_ ids: [UUID]) -> [UUID] {
    var seen: Set<UUID> = []
    return ids.filter { seen.insert($0).inserted }
  }
}
