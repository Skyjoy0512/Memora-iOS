import Foundation

// The model's connection to the Intelligence Layer. Extraction, reconciliation
// and validation live in their own types; this file only loads, schedules,
// commits and invalidates.
extension MemoraModel {
  var knowledgeSnapshot: KnowledgeSnapshot {
    KnowledgeSnapshot(items: knowledgeItems, evidence: knowledgeEvidence,
                      events: knowledgeEvents, relationships: knowledgeRelationships,
                      jobs: knowledgeJobs)
  }

  /// Reads the derived rows after the first screen is up. A read failure leaves
  /// the layer empty and reported; no row is overwritten with an empty value.
  func loadKnowledge() async {
    guard !isKnowledgeLoaded, currentTeamID == nil, !isRestoring else { return }
    let loaded: KnowledgeStore.Load?
    do {
      loaded = try await Task.detached(priority: .utility) {
        try KnowledgeStore.load()
      }.value
    } catch {
      loaded = nil
    }
    guard let loaded else {
      knowledgeUnreadableRows = 0
      isKnowledgeLoaded = true
      return
    }
    let snapshot = loaded.snapshot
    knowledgeItems = snapshot.items
    knowledgeEvidence = snapshot.evidence
    knowledgeEvents = snapshot.events
    knowledgeRelationships = snapshot.relationships
    knowledgeJobs = snapshot.jobs
    knowledgeUnreadableRows = loaded.unreadableRows
    isKnowledgeLoaded = true
    let deferred = pendingKnowledgeMeetingIDs
    pendingKnowledgeMeetingIDs = []
    for id in deferred {
      enqueueKnowledgeExtraction(sourceType: .meeting, sourceID: id)
    }
    resumeInterruptedKnowledgeJobs()
  }

  /// Jobs left running by a stop are offered again only after their lease. A
  /// succeeded job for the same revision is never run twice.
  func resumeInterruptedKnowledgeJobs() {
    let now = Date.now
    for job in knowledgeJobs where job.state == .running && job.canStart(at: now, lease: 0) {
      enqueueKnowledgeExtraction(sourceType: job.sourceType, sourceID: job.sourceID)
    }
  }

  /// A site that changed what extraction reads asks for a re-read. It only
  /// queues work; the summary, transcript or record has already been saved.
  func knowledgeSourceChanged(meetingID: UUID) {
    guard currentTeamID == nil, !isRestoring else { return }
    guard isKnowledgeLoaded else {
      // A summary can finish while the layer is still loading. Keep it for the
      // end of the load instead of silently skipping the record.
      if !pendingKnowledgeMeetingIDs.contains(meetingID) {
        pendingKnowledgeMeetingIDs.append(meetingID)
      }
      return
    }
    Task { await invalidateKnowledge(forMeeting: meetingID) }
  }

  func scheduleKnowledgeExtraction(meetingID: UUID) {
    guard isKnowledgeLoaded, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let meeting = meeting(id: meetingID), meeting.status == .ready else { return }
    enqueueKnowledgeExtraction(sourceType: .meeting, sourceID: meetingID)
  }

  private func enqueueKnowledgeExtraction(sourceType: KnowledgeSourceType, sourceID: UUID) {
    guard sourceType == .meeting else { return }
    guard !pendingKnowledgeMeetingIDs.contains(sourceID) else { return }
    pendingKnowledgeMeetingIDs.append(sourceID)
    guard !knowledgeExtractionIsRunning else { return }
    knowledgeExtractionIsRunning = true
    Task { @MainActor in
      defer { knowledgeExtractionIsRunning = false }
      while let next = pendingKnowledgeMeetingIDs.first {
        pendingKnowledgeMeetingIDs.removeFirst()
        await extractKnowledge(meetingID: next)
      }
    }
  }

  /// One original at a time, as the initial implementation: recording,
  /// transcription and summary keep their room.
  private func extractKnowledge(meetingID: UUID) async {
    guard isKnowledgeLoaded, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let meeting = meeting(id: meetingID), meeting.status == .ready else { return }
    let revision = KnowledgeSourceRevision.meeting(meeting)
    let version = KnowledgeLayer.extractionVersion
    let now = Date.now

    var job = knowledgeJobs.first {
      $0.sourceType == .meeting && $0.sourceID == meetingID
        && $0.sourceRevision == revision && $0.extractionVersion == version
    }
      ?? KnowledgeExtractionJob(sourceType: .meeting, sourceID: meetingID,
                                sourceRevision: revision, extractionVersion: version, requestedAt: now)
    guard job.state != .succeeded, job.canStart(at: now) else { return }
    guard job.start(at: now) else { return }
    jobsUpdated(job)

    // The record is re-read after the suspension above; an edit or a deletion
    // during it must not be stored under the old revision.
    guard let current = self.meeting(id: meetingID),
          current.status == .ready,
          KnowledgeSourceRevision.meeting(current) == revision else {
      job.fail(.sourceChanged)
      jobsUpdated(job)
      return
    }

    // A record's structured lists are authoritative when present. An imported
    // summary or an older record may only have the document, so reuse the
    // existing parser rather than a second summary parser.
    let parsed = SummaryResponseParser.parse(current.summary)
    let lists = MeetingKnowledgeExtractor.SummaryLists(
      decisions: current.decisions.isEmpty
        ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.decisions) : current.decisions,
      openQuestions: current.openQuestions.isEmpty
        ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.openQuestions) : current.openQuestions,
      keyPoints: current.keyPoints.isEmpty
        ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.keyPoints) : current.keyPoints)
    let candidates = MeetingKnowledgeExtractor.candidates(for: current, revision: revision, lists: lists)
    guard !candidates.isEmpty else {
      job.skip()
      jobsUpdated(job)
      return
    }

    let scope = knowledgeScope(for: current)
    let existing = knowledgeItems.filter { item in
      !Set(item.sourceIDs).isDisjoint(with: scope)
    }
    let plan = KnowledgeReconciler.plan(candidates: candidates, existing: existing, now: now)

    // Every evidence row is bound to the original it quotes; a candidate that
    // could not be traced never reaches storage. This is the same validator a
    // future model extractor must pass.
    let validator = KnowledgeEvidenceValidator(
      meeting: { [weak self] id in self?.meeting(id: id) },
      source: { [weak self] id in self?.source(id: id) },
      document: { [weak self] id in self?.documents.first { $0.id == id } })
    guard plan.evidence.allSatisfy({ $0.sourceID == current.id && $0.sourceRevision == revision
      && validator.validate($0, revision: revision) }) else {
      job.fail(.invalidOutput)
      jobsUpdated(job)
      return
    }

    var batch = KnowledgeStore.Batch()
    batch.evidence = plan.evidence
    batch.items = plan.items
    batch.events = plan.events
    batch.relationships = plan.relationships
    var updatedByID: [UUID: KnowledgeItem] = [:]
    for item in plan.updatedItems { updatedByID[item.id] = item }
    // An updated item is written as an update, not a new row.
    batch.items = (batch.items + updatedByID.values).reduce(into: [KnowledgeItem]()) { result, item in
      if !result.contains(where: { $0.id == item.id }) { result.append(item) }
    }
    job.succeed()
    batch.jobs = [job]
    do {
      try await KnowledgeStore.commitAsync(batch)
    } catch {
      // A failed write is not a failed extraction; the job keeps the failure
      // category so a retry does not look like a duplicate success.
      job.fail(.storage)
      jobsUpdated(job)
      return
    }
    // Publish only what the transaction stored, so a screen opened right after
    // the summary sees the new knowledge without a relaunch.
    for item in batch.items {
      if let index = knowledgeItems.firstIndex(where: { $0.id == item.id }) {
        knowledgeItems[index] = item
      } else {
        knowledgeItems.append(item)
      }
    }
    let knownEvidence = Set(knowledgeEvidence.map(\.id))
    knowledgeEvidence.append(contentsOf: plan.evidence.filter { !knownEvidence.contains($0.id) })
    let knownEvents = Set(knowledgeEvents.map(\.id))
    knowledgeEvents.append(contentsOf: plan.events.filter { !knownEvents.contains($0.id) })
    let knownRelationships = Set(knowledgeRelationships.map(\.id))
    knowledgeRelationships.append(contentsOf: plan.relationships.filter { !knownRelationships.contains($0.id) })
    jobsUpdated(job)
  }

  /// The originals a new meeting may be compared with: those sharing a folder,
  /// or the same calendar series. A meeting with neither is compared only with
  /// itself, which keeps two unrelated projects apart.
  private func knowledgeScope(for meeting: Meeting) -> Set<UUID> {
    let folders = Set(meeting.folderIDs)
    let series = meeting.calendarSeriesID
    guard !folders.isEmpty || series != nil else { return [meeting.id] }
    var scope: Set<UUID> = [meeting.id]
    for item in knowledgeItems {
      for sourceID in item.sourceIDs {
        guard let source = self.meeting(id: sourceID) else { continue }
        let sameFolder = !Set(source.folderIDs).isDisjoint(with: folders)
        let sameSeries = series != nil && source.calendarSeriesID == series
        if sameFolder || sameSeries {
          scope.formUnion(item.sourceIDs)
          break
        }
      }
    }
    return scope
  }

  private func jobsUpdated(_ job: KnowledgeExtractionJob) {
    if let index = knowledgeJobs.firstIndex(where: { $0.key == job.key }) {
      knowledgeJobs[index] = job
    } else {
      knowledgeJobs.append(job)
    }
  }

  // MARK: - Reading and review

  /// Builds knowledge for records that predate the layer. This is an explicit
  /// action, never a launch-time sweep: only the folder the person asked for is
  /// read, on this device, one record at a time.
  @discardableResult
  func buildKnowledge(forFolder folderID: UUID) -> Int {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil, !isRestoring else { return 0 }
    let folderIDs = aiEvidenceFolderIDs(for: folderID)
    var queued = 0
    for record in meetings where record.status == .ready
      && record.folderIDs.contains(where: folderIDs.contains)
      && !record.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      let revision = KnowledgeSourceRevision.meeting(record)
      if knowledgeJobs.contains(where: {
        $0.sourceID == record.id && $0.sourceRevision == revision
          && $0.extractionVersion == KnowledgeLayer.extractionVersion && $0.state == .succeeded
      }) { continue }
      scheduleKnowledgeExtraction(meetingID: record.id)
      queued += 1
    }
    return queued
  }

  /// Whether the folder has any record old enough to extract from.
  func canBuildKnowledge(forFolder folderID: UUID) -> Bool {
    let folderIDs = aiEvidenceFolderIDs(for: folderID)
    return meetings.contains { record in
      record.status == .ready && record.folderIDs.contains(where: folderIDs.contains)
        && !record.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
  }

  func knowledgeItems(inFolderIDs folderIDs: Set<UUID>) -> [KnowledgeItem] {
    let sourceIDs = Set(meetings.filter { !Set($0.folderIDs).isDisjoint(with: folderIDs) }.map(\.id))
    guard !sourceIDs.isEmpty else { return [] }
    return knowledgeItems.filter { !Set($0.sourceIDs).isDisjoint(with: sourceIDs) }
  }

  func knowledgeProjection(forFolder folderID: UUID) -> KnowledgeProjection {
    let folderIDs = aiEvidenceFolderIDs(for: folderID)
    let items = knowledgeItems(inFolderIDs: folderIDs)
    let ids = Set(items.map(\.id))
    return KnowledgeProjection.make(items: items, events: knowledgeEvents.filter { ids.contains($0.knowledgeItemID) },
                                    sourceIDs: Set(meetings.filter { !Set($0.folderIDs).isDisjoint(with: folderIDs) }.map(\.id)))
  }

  /// Resolves the privacy of the original an evidence row points at. A missing
  /// original returns nil, which denies external purposes.
  func knowledgePrivacy(for evidence: KnowledgeEvidence) -> RecordPrivacy? {
    switch evidence.sourceType {
    case .meeting: meeting(id: evidence.sourceID)?.effectivePrivacy
    case .source: source(id: evidence.sourceID)?.privacy
    case .document: nil
    case .task, .person: nil
    }
  }

  /// Items the current workspace may read for `purpose`.
  func readableKnowledge(_ items: [KnowledgeItem], purpose: RecordAccessPolicy.Purpose) -> [KnowledgeItem] {
    KnowledgeAccessPolicy.readable(items, snapshot: knowledgeSnapshot, purpose: purpose) { [weak self] evidence in
      self?.knowledgePrivacy(for: evidence)
    }
  }

  @discardableResult
  func confirmKnowledge(_ id: UUID) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    let plan = KnowledgeReconciler.confirm(itemID: id, in: knowledgeSnapshot)
    return await commitKnowledgePlan(plan)
  }

  @discardableResult
  func rejectKnowledge(_ id: UUID) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    let plan = KnowledgeReconciler.reject(itemID: id, in: knowledgeSnapshot)
    return await commitKnowledgePlan(plan)
  }

  @discardableResult
  func correctKnowledge(_ id: UUID, value: String, subject: String? = nil) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    let plan = KnowledgeReconciler.correct(itemID: id, value: value, subject: subject, in: knowledgeSnapshot)
    return await commitKnowledgePlan(plan)
  }

  private func commitKnowledgePlan(_ plan: KnowledgeReconciler.Plan) async -> Bool {
    guard !plan.items.isEmpty || !plan.updatedItems.isEmpty || !plan.events.isEmpty else { return false }
    var batch = KnowledgeStore.Batch()
    batch.items = plan.items
    var merged: [UUID: KnowledgeItem] = [:]
    for item in plan.updatedItems { merged[item.id] = item }
    batch.items += merged.values.filter { item in !batch.items.contains(where: { $0.id == item.id }) }
    batch.events = plan.events
    batch.relationships = plan.relationships
    do {
      try await KnowledgeStore.commitAsync(batch)
    } catch {
      return false
    }
    for item in plan.items where !knowledgeItems.contains(where: { $0.id == item.id }) {
      knowledgeItems.append(item)
    }
    for item in plan.updatedItems {
      if let index = knowledgeItems.firstIndex(where: { $0.id == item.id }) {
        knowledgeItems[index] = item
      } else {
        knowledgeItems.append(item)
      }
    }
    knowledgeEvents.append(contentsOf: plan.events)
    knowledgeRelationships.append(contentsOf: plan.relationships)
    return true
  }

  // MARK: - Invalidation

  /// A changed original marks its knowledge disputed until the new revision has
  /// been extracted. Called only at sites that really changed what extraction
  /// read, never for a folder move or a rename.
  func invalidateKnowledge(forMeeting meetingID: UUID) async {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil,
          let meeting = meeting(id: meetingID) else { return }
    let revision = KnowledgeSourceRevision.meeting(meeting)
    let plan = KnowledgeInvalidation.sourceChanged(sourceID: meetingID, currentRevision: revision,
                                                   snapshot: knowledgeSnapshot)
    guard !plan.updatedItems.isEmpty || !plan.events.isEmpty else {
      scheduleKnowledgeExtraction(meetingID: meetingID)
      return
    }
    var batch = KnowledgeStore.Batch()
    batch.items = plan.updatedItems
    batch.events = plan.events
    do {
      try await KnowledgeStore.commitAsync(batch)
    } catch {
      return
    }
    for item in plan.updatedItems {
      if let index = knowledgeItems.firstIndex(where: { $0.id == item.id }) { knowledgeItems[index] = item }
    }
    knowledgeEvents.append(contentsOf: plan.events)
    scheduleKnowledgeExtraction(meetingID: meetingID)
  }

  /// Called from the delete path after the record is gone, so no knowledge is
  /// left pointing at a missing original.
  func removeKnowledge(forMeeting meetingID: UUID) async {
    guard isKnowledgeLoaded else { return }
    let plan = KnowledgeInvalidation.sourceDeleted(sourceID: meetingID, snapshot: knowledgeSnapshot)
    var batch = KnowledgeStore.Batch()
    batch.items = plan.updatedItems
    batch.events = plan.events
    batch.removedItemIDs = plan.removedItemIDs
    batch.removedEvidenceIDs = plan.removedEvidenceIDs
    batch.removedEventIDs = plan.removedEventIDs
    batch.removedRelationshipIDs = plan.removedRelationshipIDs
    guard !batch.isEmpty else { return }
    do {
      try await KnowledgeStore.commitAsync(batch)
    } catch {
      return
    }
    let removed = Set(plan.removedItemIDs)
    let removedEvidence = Set(plan.removedEvidenceIDs)
    let removedEvents = Set(plan.removedEventIDs)
    let removedRelationships = Set(plan.removedRelationshipIDs)
    knowledgeItems.removeAll { removed.contains($0.id) }
    knowledgeEvidence.removeAll { removedEvidence.contains($0.id) }
    knowledgeEvents.removeAll { removedEvents.contains($0.id) }
    knowledgeRelationships.removeAll { removedRelationships.contains($0.id) }
    for item in plan.updatedItems {
      if let index = knowledgeItems.firstIndex(where: { $0.id == item.id }) { knowledgeItems[index] = item }
    }
    knowledgeEvents.append(contentsOf: plan.events)
  }

  /// Replaces the layer from a restored backup. Nothing resumes automatically;
  /// the caller decides which originals to extract again.
  func installKnowledge(from snapshot: KnowledgeSnapshot) {
    let sanitized = snapshot.sanitized()
    knowledgeItems = sanitized.items
    knowledgeEvidence = sanitized.evidence
    knowledgeEvents = sanitized.events
    knowledgeRelationships = sanitized.relationships
    knowledgeJobs = sanitized.jobs
    isKnowledgeLoaded = true
  }
}
