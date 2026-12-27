import Foundation

/// The rules the Intelligence Layer must never bend: a claim needs a real
/// source, an automatic pass never replaces a confirmed value, a changed
/// original stops being current, and permissions are composed, not chosen.
@main
struct KnowledgeCoreChecks {
  static func main() {
    checkEvidenceRules()
    checkItems()
    checkSnapshot()
    checkReconciliation()
    checkSemanticChanges()
    checkResolution()
    checkReview()
    checkProjection()
    checkLedger()
    checkInvalidation()
    checkAccessPolicy()
    checkScope()
    checkJobs()
    print("KnowledgeCoreChecks: passed (evidence, review/state separation, updates as proposals, resolve/reopen, rejection, projection, ledger grouping, invalidation, composed permissions, scoped reads, idempotent jobs)")
  }

  // MARK: - Fixtures

  static let sourceA = UUID()
  static let sourceB = UUID()
  static let segmentID = UUID()

  static func evidence(source: UUID = sourceA, segment: UUID? = nil, excerpt: String = "予算は500万円で承認",
                       revision: String = "r1") -> KnowledgeEvidence {
    KnowledgeEvidence(
      sourceType: .meeting, sourceID: source, transcriptSegmentID: segment,
      audioStartTime: segment == nil ? nil : 10, audioEndTime: segment == nil ? nil : 20,
      excerpt: excerpt, sourceFingerprint: revision, sourceRevision: revision,
      recordedAt: Date(timeIntervalSince1970: 1_800_000_000),
      extractionVersion: KnowledgeLayer.extractionVersion)
  }

  static func candidate(kind: KnowledgeKind, key: String, value: String,
                        status: KnowledgeStatus = .active, evidence: [KnowledgeEvidence]? = nil,
                        at: Date = Date(timeIntervalSince1970: 1_800_000_000)) -> KnowledgeCandidate {
    KnowledgeCandidate(
      kind: kind, subjectKey: key, subject: String(value.prefix(60)), value: value,
      status: status, origin: .summaryExtraction, effectiveAt: at,
      evidence: evidence ?? [Self.evidence(excerpt: value)])
  }

  static func item(kind: KnowledgeKind = .decision, key: String = "topic:予算:decision",
                   value: String = "予算は500万円で承認", status: KnowledgeStatus = .active,
                   review: KnowledgeReviewState = .unreviewed,
                   origin: KnowledgeOrigin = .summaryExtraction,
                   effectiveAt: Date = Date(timeIntervalSince1970: 1_800_000_000),
                   evidenceIDs: [UUID], sourceIDs: [UUID] = [sourceA]) -> KnowledgeItem {
    KnowledgeItem(
      kind: kind, subjectKey: key, subject: String(value.prefix(60)), currentValue: value,
      status: status, reviewState: review, origin: origin,
      createdAt: effectiveAt,
      updatedAt: effectiveAt,
      effectiveAt: effectiveAt,
      evidenceIDs: evidenceIDs, sourceIDs: sourceIDs)
  }

  // MARK: - Evidence

  static func checkEvidenceRules() {
    precondition(KnowledgeEvidenceRule.normalized(" 予算は\n500万円 ") == "予算は500万円")
    precondition(KnowledgeEvidenceRule.excerptOccurs("予算は 500万円", in: "本日、予算は500万円で承認しました。"))
    precondition(!KnowledgeEvidenceRule.excerptOccurs("予算", in: "本日、予算は500万円で承認しました。"),
                 "a two-character quote matched everything")
    precondition(!KnowledgeEvidenceRule.excerptOccurs("予算は800万円", in: "本日、予算は500万円で承認しました。"),
                 "a paraphrase was accepted as a quote")
    precondition(KnowledgeEvidenceRule.timeRangeIsValid(
      start: 12, end: 18, segmentStart: 10, segmentEnd: 20, duration: 60))
    precondition(!KnowledgeEvidenceRule.timeRangeIsValid(
      start: 25, end: 30, segmentStart: 10, segmentEnd: 20, duration: 60),
      "a quote outside its segment was accepted")
    precondition(!KnowledgeEvidenceRule.timeRangeIsValid(
      start: 10, end: 70, segmentStart: nil, segmentEnd: nil, duration: 60),
      "a quote beyond the recording was accepted")
    precondition(!KnowledgeEvidenceRule.pageIsValid(3, pageCount: 2))

    var malformed = evidence()
    malformed.audioStartTime = 5
    malformed.audioEndTime = 4
    precondition(!malformed.isWellFormed)
    var wrongType = evidence(segment: segmentID)
    wrongType.sourceType = .source
    precondition(!wrongType.isWellFormed, "a page source claimed a transcript segment")
  }

  // MARK: - Items

  static func checkItems() {
    var untraced = item(evidenceIDs: [], sourceIDs: [sourceA])
    precondition(untraced.validated() == nil, "an extracted claim without evidence survived")
    untraced.origin = .userEdit
    precondition(untraced.validated() != nil, "a person's own note required a citation")

    var duplicateIDs = item(evidenceIDs: [UUID(), UUID()])
    duplicateIDs.evidenceIDs = [duplicateIDs.evidenceIDs[0], duplicateIDs.evidenceIDs[0]]
    precondition(duplicateIDs.validated()?.evidenceIDs.count == 1)

    var empty = item(evidenceIDs: [UUID()])
    empty.currentValue = "   "
    precondition(empty.validated() == nil)
    var huge = item(evidenceIDs: [UUID()])
    huge.currentValue = String(repeating: "長", count: KnowledgeItem.maximumValueLength + 1)
    precondition(huge.validated() == nil)

    let confirmed = item(review: .confirmed, evidenceIDs: [UUID()])
    precondition(confirmed.isProtectedFromAutomaticRewrite)
    let corrected = item(origin: .userEdit, evidenceIDs: [UUID()])
    precondition(corrected.isProtectedFromAutomaticRewrite)
    precondition(item(status: .superseded, evidenceIDs: [UUID()]).isCurrent == false)
  }

  // MARK: - Snapshot

  static func checkSnapshot() {
    let goodEvidence = evidence()
    let missing = UUID()
    let orphan = item(evidenceIDs: [missing])
    let supported = item(evidenceIDs: [goodEvidence.id])
    let event = KnowledgeEvent(knowledgeItemID: supported.id, eventType: .established,
                               newValue: supported.currentValue,
                               effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                               evidenceIDs: [goodEvidence.id], origin: .summaryExtraction)
    let unsupportedEvent = KnowledgeEvent(knowledgeItemID: supported.id, eventType: .established,
                                          newValue: "x", effectiveAt: .now, evidenceIDs: [],
                                          origin: .summaryExtraction)
    let relation = KnowledgeRelationship(fromID: supported.id, toID: UUID(),
                                         relationshipType: .relatedTo, evidenceIDs: [goodEvidence.id])
    let jobOld = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceA, sourceRevision: "r1",
                                        extractionVersion: 1, state: .succeeded,
                                        requestedAt: Date(timeIntervalSince1970: 100))
    var jobNew = jobOld
    jobNew.state = .succeeded
    jobNew.requestedAt = Date(timeIntervalSince1970: 200)
    let snapshot = KnowledgeSnapshot(
      items: [orphan, supported], evidence: [goodEvidence], events: [event, unsupportedEvent],
      relationships: [relation], jobs: [jobOld, jobNew]).sanitized()
    precondition(snapshot.items.count == 2)
    precondition(snapshot.items.first(where: { $0.id == orphan.id })?.status == .disputed,
                 "an item without evidence stayed current")
    precondition(snapshot.events == [event], "an unsupported event survived")
    precondition(snapshot.relationships.isEmpty, "a relationship to a missing item survived")
    precondition(snapshot.jobs == [jobNew], "duplicate jobs were kept")
  }

  // MARK: - Reconciliation

  static func checkReconciliation() {
    let first = candidate(kind: .decision, key: "topic:予算:decision",
                          value: "予算は500万円で承認", at: Date(timeIntervalSince1970: 1_800_000_000))
    let created = KnowledgeReconciler.plan(candidates: [first], existing: [])
    precondition(created.items.count == 1)
    let firstItem = created.items[0]
    precondition(firstItem.status == .active && firstItem.reviewState == .unreviewed)
    precondition(created.events.count == 1 && created.events[0].eventType == .established)
    precondition(firstItem.eventIDs == [created.events[0].id])
    precondition(created.evidence.count == 1)

    // Repeating the same assertion at a later meeting is a reaffirmation.
    let repeated = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は500万円で承認",
                             at: Date(timeIntervalSince1970: 1_800_600_000))],
      existing: created.items, evidence: created.evidence)
    precondition(repeated.items.isEmpty, "the same decision was created twice")
    precondition(repeated.updatedItems.count == 1 && repeated.updatedItems[0].revision == 2)
    precondition(repeated.events.count == 1 && repeated.events[0].eventType == .reaffirmed)
    precondition(repeated.updatedItems[0].evidenceIDs == repeated.evidence.map(\.id),
                 "the reaffirmation cited an older revision")
    precondition(repeated.updatedItems[0].sourceIDs == repeated.evidence.map(\.sourceID))

    // A second meeting supports the same decision: both evidence rows stay,
    // and both sources remain in the privacy set.
    let secondEvidence = evidence(source: sourceB, excerpt: "予算は500万円で承認")
    let secondMeeting = candidate(kind: .decision, key: "topic:予算:decision",
                                  value: "予算は500万円で承認",
                                  evidence: [secondEvidence],
                                  at: Date(timeIntervalSince1970: 1_800_700_000))
    let crossMeeting = KnowledgeReconciler.plan(
      candidates: [secondMeeting], existing: created.items, evidence: created.evidence)
    let crossItem = crossMeeting.updatedItems.first
    precondition(crossItem?.evidenceIDs.count == 2,
                 "a reaffirmation at another meeting lost the earlier evidence")
    precondition(crossItem?.sourceIDs == [sourceA, sourceB],
                 "the privacy set lost a source after a reaffirmation")

    // A disputed item comes back when the new revision says the same thing.
    var disputed = created.items[0]
    disputed.status = .disputed
    let restored = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は500万円で承認",
                             at: Date(timeIntervalSince1970: 1_800_900_000))],
      existing: [disputed])
    precondition(restored.updatedItems.first?.status == .active,
                 "a disputed item stayed disputed after the same value was re-extracted")

    // A meeting imported later but describing an earlier moment is history, not
    // a proposal to revert the newer answer.
    let backfilled = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は400万円で承認",
                             at: Date(timeIntervalSince1970: 1_799_000_000))],
      existing: created.items)
    precondition(backfilled.items.first?.status == .superseded)
    precondition(backfilled.relationships.contains {
      $0.fromID == firstItem.id && $0.toID == backfilled.items[0].id && $0.relationshipType == .supersedes
    }, "an older importer did not become history")

    // A new value is a proposal, and the old item stays current.
    let changed = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は800万円に増額",
                             at: Date(timeIntervalSince1970: 1_801_200_000))],
      existing: created.items)
    precondition(changed.items.count == 1)
    let proposal = changed.items[0]
    precondition(proposal.status == .proposed)
    precondition(changed.updatedItems.isEmpty, "an unreviewed value was replaced automatically")
    precondition(changed.relationships.contains { $0.relationshipType == .supersedes && $0.fromID == proposal.id })
    precondition(changed.events.contains { $0.eventType == .contradicted && $0.knowledgeItemID == proposal.id })
    precondition(proposal.eventIDs.count == 1)

    // Repeating a proposal at a later meeting does not confirm it.
    let proposalRepeated = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は800万円に増額",
                             at: Date(timeIntervalSince1970: 1_801_300_000))],
      existing: [proposal])
    precondition(proposalRepeated.updatedItems.first?.status == .proposed,
                 "a repeated proposal became current without review")

    // The current answer is still the old one until the proposal is confirmed.
    let snapshot = KnowledgeSnapshot(items: created.items + changed.items,
                                     evidence: created.evidence + changed.evidence,
                                     events: created.events + changed.events,
                                     relationships: changed.relationships, jobs: [])
    let current = snapshot.items.filter { $0.isCurrent && $0.subjectKey == "topic:予算:decision" }
    precondition(current.count == 2)
    precondition(current.first(where: { $0.status == .active })?.currentValue == "予算は500万円で承認")

    let confirmed = KnowledgeReconciler.confirm(itemID: proposal.id, in: snapshot)
    precondition(confirmed.updatedItems.contains(where: {
      $0.id == proposal.id && $0.reviewState == .confirmed && $0.status == .active
    }), "a confirmed proposal did not become the current value")
    precondition(confirmed.updatedItems.contains(where: { $0.id == firstItem.id && $0.status == .superseded }),
                 "confirming the change did not retire the old value")
    precondition(confirmed.events.contains { $0.knowledgeItemID == firstItem.id && $0.eventType == .updated })

    // A rejected candidate is not offered again unchanged.
    let rejected = KnowledgeReconciler.reject(itemID: changed.items[0].id,
                                              in: KnowledgeSnapshot(items: created.items + changed.items,
                                                                    evidence: created.evidence + changed.evidence,
                                                                    events: created.events + changed.events,
                                                                    relationships: changed.relationships, jobs: []))
    precondition(rejected.updatedItems.first?.reviewState == .rejected)
    var afterRejection = KnowledgeSnapshot(items: created.items + changed.items,
                                           evidence: created.evidence + changed.evidence,
                                           events: created.events + changed.events,
                                           relationships: changed.relationships, jobs: [])
    afterRejection.items = afterRejection.items.map { $0.id == changed.items[0].id ? rejected.updatedItems[0] : $0 }
    let repeatedAfterRejection = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は800万円に増額",
                             at: Date(timeIntervalSince1970: 1_801_200_000))],
      existing: afterRejection.items)
    precondition(repeatedAfterRejection.items.isEmpty, "a rejected candidate was offered again")

    // A different value is new information and may be proposed.
    let differentAfterRejection = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は900万円に増額")],
      existing: afterRejection.items)
    precondition(differentAfterRejection.items.count == 1)

    // A person's correction is protected from a later automatic rewrite.
    let corrected = KnowledgeReconciler.correct(itemID: firstItem.id, value: "予算は520万円で承認",
                                                subject: nil, in: KnowledgeSnapshot(items: created.items))
    precondition(corrected.updatedItems[0].origin == .userEdit && corrected.updatedItems[0].reviewState == .confirmed)
    let rewrite = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は500万円で承認")],
      existing: corrected.updatedItems)
    precondition(rewrite.updatedItems.isEmpty, "an automatic pass rewrote a corrected value")
    precondition(rewrite.items.count == 1 && rewrite.items[0].status == .proposed,
                 "a corrected value was not protected from automatic replacement")
    precondition(corrected.updatedItems[0].currentValue == "予算は520万円で承認")

    // Repeating a confirmed value may add support but never rewrites the value,
    // its state or the review the person already made.
    var confirmedReview = corrected.updatedItems[0]
    confirmedReview.status = .active
    let reaffirm = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:予算:decision", value: "予算は520万円で承認")],
      existing: [confirmedReview])
    precondition(reaffirm.updatedItems.count == 1)
    precondition(reaffirm.updatedItems[0].currentValue == "予算は520万円で承認")
    precondition(reaffirm.updatedItems[0].reviewState == .confirmed)
    precondition(reaffirm.updatedItems[0].origin == .userEdit)
    precondition(reaffirm.events.contains { $0.eventType == .reaffirmed },
                 "a repeated value was not recorded as a reaffirmation")
  }

  // MARK: - Scope

  static func checkScope() {
    let folderA = KnowledgeScope(kind: .folder, identifier: "a", sourceIDs: [sourceA],
                                 workspaceID: nil)
    let folderB = KnowledgeScope(kind: .folder, identifier: "b", sourceIDs: [sourceB],
                                 workspaceID: nil)
    let cross = item(evidenceIDs: [UUID(), UUID()], sourceIDs: [sourceA, sourceB])
    precondition(folderA.allows(cross), "an item supported by this folder was not readable")
    precondition(!folderB.owns(cross), "a folder claimed ownership of a shared item")
    let unrelated = KnowledgeScope(kind: .folder, identifier: "c",
                                   sourceIDs: [UUID()], workspaceID: nil)
    precondition(!unrelated.allows(cross),
                 "a shared source pulled an item into an unrelated folder")
    precondition(folderA.items(from: [cross]).count == 1)
    precondition(folderA.ownedItems(from: [cross]).isEmpty,
                 "a shared item became writable inside one folder")

    var team = item(evidenceIDs: [UUID()], sourceIDs: [sourceA])
    team.workspaceID = "team-1"
    precondition(!folderA.allows(team), "a team item was readable in the personal workspace")
    let teamScope = KnowledgeScope(kind: .folder, identifier: "a", sourceIDs: [sourceA],
                                   workspaceID: "team-1")
    precondition(teamScope.allows(team))

    let evidenceA = evidence(source: sourceA)
    let event = KnowledgeEvent(knowledgeItemID: cross.id, eventType: .updated,
                               newValue: cross.currentValue,
                               effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                               evidenceIDs: [evidenceA.id], origin: .summaryExtraction)
    precondition(folderA.allows(event, evidenceByID: [evidenceA.id: evidenceA]))
    precondition(!unrelated.allows(event, evidenceByID: [evidenceA.id: evidenceA]),
                 "an event from another folder was visible")
    let unsupported = KnowledgeEvent(knowledgeItemID: cross.id, eventType: .reviewed,
                                     newValue: cross.currentValue,
                                     effectiveAt: Date(timeIntervalSince1970: 1_800_000_000),
                                     origin: .userEdit)
    precondition(unrelated.allows(unsupported, evidenceByID: [:]),
                 "a person's own review note was hidden")
  }

  // MARK: - Semantic changes

  static func checkSemanticChanges() {
    let at = Date(timeIntervalSince1970: 1_800_000_000)
    let old = item(kind: .decision, key: "l2:decision:リリース日", value: "リリースは12月20日",
                   evidenceIDs: [UUID()])
    let changed = KnowledgeCandidate(
      kind: .decision, subjectKey: "l2:decision:リリース予定", subject: "リリース予定",
      value: "リリースは1月10日に変更", status: .active, origin: .transcriptExtraction,
      effectiveAt: at, evidence: [evidence(excerpt: "リリースは1月10日に変更")],
      change: KnowledgeCandidate.Change(relation: .supersedes,
                                        previousValue: "リリースは12月20日",
                                        reason: "認証の見直し"))
    let plan = KnowledgeReconciler.plan(candidates: [changed], existing: [old])
    precondition(plan.items.count == 1 && plan.items[0].status == .proposed,
                 "a named previous value did not become a change proposal")
    precondition(plan.updatedItems.isEmpty, "the old value was replaced without confirmation")
    precondition(plan.events.contains { $0.eventType == .contradicted && $0.reason == "認証の見直し" },
                 "the change reason was lost")

    // Two items with the same value cannot be told apart, so the new statement
    // stays a separate item and no old value is touched.
    let twinA = item(kind: .decision, key: "a", value: "リリースは12月20日", evidenceIDs: [UUID()])
    let twinB = item(kind: .decision, key: "b", value: "リリースは12月20日", evidenceIDs: [UUID()])
    let ambiguous = KnowledgeReconciler.plan(candidates: [changed], existing: [twinA, twinB])
    precondition(ambiguous.items.count == 1 && ambiguous.items[0].status == .active,
                 "an ambiguous previous value was merged")
    precondition(ambiguous.updatedItems.isEmpty)

    // A semantic answer may close a question it names verbatim even when the
    // answer sentence does not contain the question.
    let questionValue = "API仕様の詳細を確認する"
    let question = item(kind: .openQuestion,
                        key: "question:" + KnowledgeSubjectKey.normalized(questionValue),
                        value: questionValue, status: .unresolved, evidenceIDs: [UUID()])
    let answer = KnowledgeCandidate(
      kind: .decision, subjectKey: "l2:decision:API仕様", subject: "API仕様",
      value: "API仕様はRESTで確定", status: .active, origin: .transcriptExtraction,
      effectiveAt: at, evidence: [evidence(excerpt: "API仕様はRESTで確定")],
      change: KnowledgeCandidate.Change(relation: .resolves, previousValue: questionValue))
    let resolved = KnowledgeReconciler.plan(candidates: [answer], existing: [question])
    precondition(resolved.updatedItems.count == 1 && resolved.updatedItems[0].status == .resolved,
                 "a named question was not resolved")
    precondition(resolved.events.contains { $0.eventType == .resolved && $0.newValue == answer.value })
    precondition(resolved.relationships.contains { $0.relationshipType == .resolves })
  }

  // MARK: - Resolution and reopening

  static func checkResolution() {
    let questionValue = "API仕様の詳細を確認する"
    let question = item(kind: .openQuestion, key: "question:" + KnowledgeSubjectKey.normalized(questionValue),
                        value: questionValue, status: .unresolved, evidenceIDs: [UUID()])
    let answer = candidate(kind: .decision, key: "topic:api:decision",
                           value: "API仕様の詳細を確認する。次回までに回答する")
    let plan = KnowledgeReconciler.plan(candidates: [answer], existing: [question])
    precondition(plan.updatedItems.count == 1)
    precondition(plan.updatedItems[0].status == .resolved)
    precondition(plan.events.contains { $0.eventType == .resolved && $0.knowledgeItemID == question.id })
    precondition(plan.relationships.contains { $0.relationshipType == .resolves && $0.toID == question.id })

    // The same question raised again after it was answered reopens it.
    let reopened = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .openQuestion,
                             key: "question:" + KnowledgeSubjectKey.normalized(questionValue),
                             value: questionValue, status: .unresolved)],
      existing: plan.updatedItems)
    precondition(reopened.updatedItems.count == 1 && reopened.updatedItems[0].status == .unresolved)
    precondition(reopened.events.contains { $0.eventType == .reopened })

    // A question that is merely mentioned in a different sentence is not answered.
    let unrelated = KnowledgeReconciler.plan(
      candidates: [candidate(kind: .decision, key: "topic:other:decision", value: "別の話題を決定した")],
      existing: [question])
    precondition(unrelated.updatedItems.isEmpty, "an unrelated decision resolved a question")
  }

  // MARK: - Review

  static func checkReview() {
    let evidenceRow = evidence()
    let pending = item(review: .unreviewed, evidenceIDs: [evidenceRow.id])
    let confirmed = KnowledgeReconciler.confirm(itemID: pending.id,
                                                in: KnowledgeSnapshot(items: [pending], evidence: [evidenceRow]))
    precondition(confirmed.updatedItems.first?.reviewState == .confirmed)
    precondition(confirmed.events.first?.eventType == .reviewed)

    // A proposal that a newer effective value has overtaken is closed, not
    // promoted over the newer value.
    let newer = item(key: "topic:予算:decision", value: "予算は800万円に増額",
                     review: .confirmed, effectiveAt: Date(timeIntervalSince1970: 1_801_000_000),
                     evidenceIDs: [evidenceRow.id])
    let stale = item(key: "topic:予算:decision", value: "予算は600万円",
                     status: .proposed, effectiveAt: Date(timeIntervalSince1970: 1_800_500_000),
                     evidenceIDs: [evidenceRow.id])
    let stalePlan = KnowledgeReconciler.confirm(
      itemID: stale.id, in: KnowledgeSnapshot(items: [stale, newer], evidence: [evidenceRow]))
    precondition(stalePlan.updatedItems.first?.status == .withdrawn,
                 "a stale proposal was promoted over a newer value")
    precondition(stalePlan.updatedItems.first?.reviewState != .rejected)
    precondition(stalePlan.events.first?.eventType == .withdrawn)
    precondition(!stalePlan.updatedItems.contains { $0.id == newer.id },
                 "confirming a stale proposal changed the newer value")
    precondition(stalePlan.updatedItems.first?.currentValue == stale.currentValue)
    let resolvedQuestion = item(kind: .openQuestion, key: "question:x", value: "確認する",
                                status: .resolved, evidenceIDs: [evidenceRow.id])
    precondition(KnowledgeReconciler.confirm(itemID: resolvedQuestion.id,
                                             in: KnowledgeSnapshot(items: [resolvedQuestion],
                                                                   evidence: [evidenceRow])).updatedItems.isEmpty,
                 "a resolved question was confirmed as a current value")

    // A rejection is not a one-way door: the person can put the candidate back.
    let rejected = KnowledgeReconciler.reject(itemID: pending.id,
                                              in: KnowledgeSnapshot(items: [pending],
                                                                    evidence: [evidenceRow]))
    precondition(rejected.updatedItems.first?.reviewState == .rejected)
    let restored = KnowledgeReconciler.restoreRejected(
      itemID: pending.id,
      in: KnowledgeSnapshot(items: rejected.updatedItems, evidence: [evidenceRow]))
    precondition(restored.updatedItems.first?.reviewState == .unreviewed)
    precondition(restored.events.first?.eventType == .restored)
    precondition(restored.updatedItems.first?.currentValue == pending.currentValue)
  }

  // MARK: - Projection

  static func checkProjection() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let shared = item(evidenceIDs: [UUID()], sourceIDs: [sourceA, sourceB])
    let open = item(kind: .openQuestion, key: "question:1", value: "確認する",
                    status: .unresolved, evidenceIDs: [UUID()], sourceIDs: [sourceA])
    let rejected = item(review: .rejected, evidenceIDs: [UUID()], sourceIDs: [sourceA])
    let historical = item(status: .superseded, evidenceIDs: [UUID()], sourceIDs: [sourceA])
    let proposed = item(value: "予算は800万円に増額", status: .proposed,
                        evidenceIDs: [UUID()], sourceIDs: [sourceA])
    let oldEvent = KnowledgeEvent(knowledgeItemID: shared.id, eventType: .established,
                                  newValue: shared.currentValue,
                                  effectiveAt: now.addingTimeInterval(-8 * 24 * 3600),
                                  evidenceIDs: shared.evidenceIDs, origin: .summaryExtraction)
    let recentEvent = KnowledgeEvent(knowledgeItemID: shared.id, eventType: .updated,
                                     newValue: shared.currentValue, effectiveAt: now.addingTimeInterval(-3600),
                                     evidenceIDs: shared.evidenceIDs, origin: .userEdit)
    let projection = KnowledgeProjection.make(items: [shared, open, rejected, historical, proposed],
                                              events: [oldEvent, recentEvent],
                                              sourceIDs: [sourceA], now: now)
    precondition(projection.decisionCount == 1,
                 "a proposal or rejected item was counted as a current decision")
    precondition(projection.openQuestionCount == 1)
    precondition(projection.reviewCandidateCount == 3,
                 "rejected or historical items became review candidates")
    precondition(projection.recentChangeCount == 1, "an old event counted as recent")
    precondition(projection.compactLabel == "決定1件・決まっていないこと1件・確認待ち3件")
    precondition(KnowledgeProjection.make(items: [shared], events: [], sourceIDs: [UUID()]).isEmpty)
  }

  // MARK: - Ledger

  static func checkLedger() {
    let evidenceID = UUID()
    func make(_ value: String, status: KnowledgeStatus, review: KnowledgeReviewState = .unreviewed,
              at: TimeInterval) -> KnowledgeItem {
      KnowledgeItem(
        kind: .decision, subjectKey: "topic:予算:decision", subject: "予算",
        currentValue: value, status: status, reviewState: review, origin: .summaryExtraction,
        createdAt: Date(timeIntervalSince1970: at), updatedAt: Date(timeIntervalSince1970: at),
        effectiveAt: Date(timeIntervalSince1970: at), evidenceIDs: [evidenceID], sourceIDs: [sourceA])
    }
    let current = make("予算は800万円", status: .active, at: 200)
    let proposal = make("予算は900万円", status: .proposed, at: 300)
    let history = make("予算は500万円", status: .superseded, at: 100)
    let rejected = make("予算は1000万円", status: .proposed, review: .rejected, at: 400)
    let unkeyed = KnowledgeItem(
      kind: .decision, subjectKey: nil, subject: "別件", currentValue: "別件を決定",
      status: .active, origin: .summaryExtraction, effectiveAt: Date(timeIntervalSince1970: 150),
      evidenceIDs: [evidenceID], sourceIDs: [sourceA])
    let entries = KnowledgeLedger.entries(items: [history, current, proposal, rejected, unkeyed], kind: .decision)
    precondition(entries.count == 2, "rejected or unkeyed items were grouped incorrectly")
    let budget = entries.first { $0.subject == "予算" }
    precondition(budget?.current?.id == current.id, "the current value was not chosen")
    precondition(budget?.currentValue == "予算は800万円")
    precondition(budget?.proposals.map(\.id) == [proposal.id])
    precondition(budget?.history.map(\.id) == [history.id])
    precondition(!entries.contains { $0.proposals.contains { $0.id == rejected.id } }, "a rejected proposal entered the ledger")
    precondition(entries.first?.subject == "予算", "the ledger was not ordered by latest activity")
    precondition(entries.contains { $0.subject == "別件" && $0.current?.id == unkeyed.id },
                 "an item without a subject key disappeared")
    let questions = KnowledgeLedger.entries(items: [current], kind: .openQuestion)
    precondition(questions.isEmpty, "a decision appeared in the open-question ledger")
    let rejectedLedger = KnowledgeLedger.rejectedEntries(
      items: [history, current, proposal, rejected, unkeyed], kind: .decision)
    precondition(rejectedLedger.count == 1, "a rejected candidate disappeared from the audit")
    precondition(rejectedLedger.first?.currentValue == "予算は1000万円")
    precondition(rejectedLedger.first?.history.first?.id == rejected.id)
  }

  // MARK: - Invalidation

  static func checkInvalidation() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let oldEvidence = evidence(revision: "r1")
    let otherEvidence = evidence(source: sourceB, excerpt: "別の根拠", revision: "r1")
    let single = item(evidenceIDs: [oldEvidence.id], sourceIDs: [sourceA])
    let mixed = item(evidenceIDs: [oldEvidence.id, otherEvidence.id], sourceIDs: [sourceA, sourceB])
    let authored = item(origin: .userEdit, evidenceIDs: [oldEvidence.id], sourceIDs: [sourceA])
    let snapshot = KnowledgeSnapshot(items: [single, mixed, authored],
                                     evidence: [oldEvidence, otherEvidence], events: [], relationships: [])
    let changed = KnowledgeInvalidation.sourceChanged(sourceID: sourceA, currentRevision: "r2",
                                                      snapshot: snapshot, now: now)
    precondition(changed.updatedItems.count == 3)
    precondition(changed.updatedItems.allSatisfy { $0.status == .disputed })
    precondition(changed.events.contains { $0.eventType == .contradicted })

    let deleted = KnowledgeInvalidation.sourceDeleted(sourceID: sourceA, snapshot: snapshot, now: now)
    precondition(deleted.removedItemIDs == [single.id], "a single-source item survived its original")
    precondition(Set(deleted.removedEvidenceIDs) == [oldEvidence.id])
    let mixedUpdate = deleted.updatedItems.first { $0.id == mixed.id }
    precondition(mixedUpdate?.evidenceIDs == [otherEvidence.id] && mixedUpdate?.sourceIDs == [sourceB],
                 "a shared item lost its remaining evidence or kept the deleted one")
    let authoredUpdate = deleted.updatedItems.first { $0.id == authored.id }
    precondition(authoredUpdate != nil && authoredUpdate?.evidenceIDs.isEmpty == true,
                 "a person's own note was deleted with its citation")

    // A revision that did not change does not mark anything.
    let unchanged = KnowledgeInvalidation.sourceChanged(sourceID: sourceA, currentRevision: "r1",
                                                        snapshot: snapshot, now: now)
    precondition(unchanged.updatedItems.isEmpty)
  }

  // MARK: - Permissions

  static func checkAccessPolicy() {
    let evidenceA = evidence(source: sourceA)
    let evidenceB = evidence(source: sourceB, excerpt: "別の根拠")
    let shared = item(evidenceIDs: [evidenceA.id, evidenceB.id], sourceIDs: [sourceA, sourceB])
    let general = RecordPrivacy(classification: .general, allowsCloudAI: true,
                                allowsAutomaticAgentAccess: true, allowsAutomaticWebhook: true)
    let restricted = RecordPrivacy(classification: .sensitive)

    func allows(_ purpose: RecordAccessPolicy.Purpose, _ map: [UUID: RecordPrivacy]) -> Bool {
      KnowledgeAccessPolicy.allows(shared, evidence: [evidenceA, evidenceB], purpose: purpose) { map[$0.sourceID] }
    }
    precondition(allows(.cloudAI, [sourceA: general, sourceB: general]))
    precondition(!allows(.cloudAI, [sourceA: general, sourceB: restricted]),
                 "a restricted source was bypassed by a general one")
    precondition(!allows(.automaticAgent, [sourceA: general, sourceB: restricted]))
    precondition(!allows(.cloudAI, [sourceA: general]), "missing evidence privacy was treated as permission")
    precondition(allows(.onDeviceAI, [sourceA: general, sourceB: restricted]),
                 "on-device reading was denied")
    // A corrupted package may repeat an evidence row; reading must not crash.
    let duplicated = KnowledgeSnapshot(items: [shared], evidence: [evidenceA, evidenceA])
    precondition(KnowledgeAccessPolicy.readable([shared], snapshot: duplicated, purpose: .onDeviceAI) { _ in general }.count == 1)

    var rejected = shared
    rejected.reviewState = .rejected
    precondition(!KnowledgeAccessPolicy.allows(rejected, evidence: [evidenceA], purpose: .onDeviceAI) { _ in general })

    // One citation that no longer resolves denies the item for a purpose that
    // leaves the device. It must not shrink to the citations that remain.
    let missingRow = KnowledgeSnapshot(items: [shared], evidence: [evidenceA])
    let cloudAllowed = KnowledgeAccessPolicy.readable(
      [shared], snapshot: missingRow, purpose: .cloudAI) { [sourceA: general][$0.sourceID] }
    precondition(cloudAllowed.isEmpty, "an item travelled with an unresolved citation")
    let localAllowed = KnowledgeAccessPolicy.readable(
      [shared], snapshot: missingRow, purpose: .onDeviceAI) { [sourceA: general][$0.sourceID] }
    precondition(localAllowed.count == 1, "on-device reading was denied by a missing citation")
  }

  // MARK: - Jobs

  static func checkJobs() {
    var job = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceA,
                                     sourceRevision: "r1", extractionVersion: 1)
    let key = job.key
    precondition(!key.isEmpty && key == job.key)
    precondition(job.canStart(at: .now))
    let attempt = UUID()
    precondition(job.start(attemptID: attempt, at: Date(timeIntervalSince1970: 1_800_000_000)))
    precondition(job.state == .running && job.retryCount == 1 && job.attemptID == attempt)
    precondition(!job.canStart(at: Date(timeIntervalSince1970: 1_800_000_100)))
    precondition(job.canStart(at: Date(timeIntervalSince1970: 1_800_000_000 + 16 * 60)),
                 "an interrupted job never recovered")
    job.succeed(at: Date(timeIntervalSince1970: 1_800_000_000))
    precondition(job.state == .succeeded && !job.canStart(at: .now))
    precondition(job.key == key, "the job key changed with its state")

    var failing = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceA,
                                         sourceRevision: "r2", extractionVersion: 1)
    failing.start()
    failing.fail(.storage)
    precondition(failing.canStart(at: .now))
    failing.start()
    failing.fail(.storage)
    precondition(!failing.canStart(at: .now), "a failed job retried without a limit")

    let otherRevision = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceA,
                                               sourceRevision: "r3", extractionVersion: 1)
    precondition(otherRevision.key != key)
    precondition(otherRevision.supersedes(job))

    var cancelled = KnowledgeExtractionJob(sourceType: .meeting, sourceID: sourceB,
                                           sourceRevision: "r1", extractionVersion: 1)
    precondition(cancelled.start())
    cancelled.cancel(.sourceMissing)
    precondition(cancelled.state == .cancelled)
    precondition(!cancelled.canStart(at: .now), "a cancelled job ran again")
    precondition(cancelled.isTerminal)

    let encoded = try? JSONEncoder().encode(job)
    if let encoded, let decoded = try? JSONDecoder().decode(KnowledgeExtractionJob.self, from: encoded) {
      precondition(decoded == job)
    } else {
      preconditionFailure("a job did not survive encoding")
    }
  }
}
