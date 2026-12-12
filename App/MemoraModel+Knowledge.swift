import Foundation

// The model's connection to the Intelligence Layer. Extraction, reconciliation
// and validation live in their own types; this file only loads, schedules,
// commits and invalidates.
//
// Every write goes through `knowledgeWriteQueue`: the plan, the commit and the
// in-memory publish are one turn, so an extraction that started earlier cannot
// land on top of a review that finished later. The store additionally checks
// the layer's generation, which catches a second process or a restore.
extension MemoraModel {
  var knowledgeSnapshot: KnowledgeSnapshot {
    KnowledgeSnapshot(items: knowledgeItems, evidence: knowledgeEvidence,
                      events: knowledgeEvents, relationships: knowledgeRelationships,
                      jobs: knowledgeJobs)
  }

  // MARK: - Loading

  /// Reads the derived rows after the first screen is up. A read failure is
  /// reported, not shown as an empty layer: building knowledge over rows that
  /// could not be read would look like success while hiding data.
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
      knowledgeTruncatedRows = 0
      knowledgeLoadFailed = true
      isKnowledgeLoaded = true
      return
    }
    knowledgeLoadFailed = false
    publishKnowledge(loaded.snapshot, unreadable: loaded.unreadableRows,
                     truncated: loaded.truncatedRows, generation: loaded.generation)
    isKnowledgeLoaded = true
    let deferred = pendingKnowledgeMeetingIDs
    pendingKnowledgeMeetingIDs = []
    for id in deferred {
      enqueueKnowledgeExtraction(sourceType: .meeting, sourceID: id)
    }
    await pruneKnowledgeJobs()
    resumeInterruptedKnowledgeJobs()
  }

  /// Replaces the in-memory layer from storage. Called after a refused commit,
  /// where the pen was already lifted: it never runs inside the write queue.
  private func reloadKnowledgeDirect() async {
    let loaded: KnowledgeStore.Load?
    do {
      loaded = try await Task.detached(priority: .utility) {
        try KnowledgeStore.load()
      }.value
    } catch {
      loaded = nil
    }
    guard let loaded else {
      knowledgeLoadFailed = true
      return
    }
    knowledgeLoadFailed = false
    publishKnowledge(loaded.snapshot, unreadable: loaded.unreadableRows,
                     truncated: loaded.truncatedRows, generation: loaded.generation)
  }

  private func publishKnowledge(_ snapshot: KnowledgeSnapshot, unreadable: Int? = nil,
                                truncated: Int? = nil, generation: Int? = nil) {
    knowledgeItems = snapshot.items
    knowledgeEvidence = snapshot.evidence
    knowledgeEvents = snapshot.events
    knowledgeRelationships = snapshot.relationships
    knowledgeJobs = snapshot.jobs
    if let unreadable { knowledgeUnreadableRows = unreadable }
    if let truncated { knowledgeTruncatedRows = truncated }
    if let generation { knowledgeGeneration = generation }
    knowledgeContentRevision += 1
    knowledgeIndexRevision = -1
  }

  /// Jobs left running by a stop are offered again only after their lease, the
  /// same lease the normal start path uses. A succeeded job for the same input
  /// is never run twice; a request for a deleted record is never run.
  func resumeInterruptedKnowledgeJobs() {
    let now = Date.now
    var seen: Set<String> = []
    for job in knowledgeJobs {
      guard job.sourceType == .meeting, meeting(id: job.sourceID) != nil else { continue }
      switch job.state {
      case .running:
        guard job.canStart(at: now) else { continue }
      case .pending:
        break
      case .failed, .succeeded, .skipped, .cancelled:
        continue
      }
      guard seen.insert(job.key).inserted else { continue }
      enqueueKnowledgeExtraction(sourceType: .meeting, sourceID: job.sourceID)
    }
  }

  /// Drops the history a person would no longer consult and every request for a
  /// record that no longer exists. Runs after load; never removes live work.
  func pruneKnowledgeJobs() async {
    let validIDs = Set(meetings.map(\.id))
    let plan = KnowledgeStore.prune(knowledgeJobs, validMeetingIDs: validIDs)
    guard !plan.removedKeys.isEmpty else { return }
    let removed = Set(plan.removedKeys)
    var batch = KnowledgeStore.Batch()
    batch.removedJobKeys = Array(removed)
    _ = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      guard await self.writeKnowledgeBatchDirect(batch) else { return false }
      self.knowledgeJobs.removeAll { removed.contains($0.key) }
      return true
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

  // MARK: - Extraction

  /// One original at a time, as the initial implementation: recording,
  /// transcription and summary keep their room. Parsing, hashing, candidate
  /// building and evidence checks run off the main actor; only the plan against
  /// the current rows, the commit and the publish run on it.
  private func extractKnowledge(meetingID: UUID) async {
    guard isKnowledgeLoaded, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let meeting = meeting(id: meetingID), meeting.status == .ready else { return }
    let now = Date.now
    let version = KnowledgeLayer.extractionVersion
    let parts = KnowledgeSourceRevision.parts(for: meeting)
    let revision = await digest(parts)
    let source = MeetingKnowledgeSource(meeting: meeting)

    var job = knowledgeJobs.first {
      $0.matches(sourceType: .meeting, sourceID: meetingID, sourceRevision: revision,
                 extractionVersion: version)
    }
      ?? KnowledgeExtractionJob(sourceType: .meeting, sourceID: meetingID,
                                sourceRevision: revision, extractionVersion: version, requestedAt: now)
    guard job.state != .succeeded, job.canStart(at: now) else { return }
    guard job.start(at: now) else { return }
    // The running state is durable before any work starts, so a stop leaves a
    // request the next launch can recognise instead of an invisible gap.
    guard await persistJob(job) else { return }

    var candidates = await Task.detached(priority: .utility) {
      // An imported summary or an older record may only have the document, so
      // reuse the existing parser rather than a second summary parser.
      let parsed = SummaryResponseParser.parse(source.summary)
      let lists = MeetingKnowledgeExtractor.SummaryLists(
        decisions: source.decisions.isEmpty
          ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.decisions) : source.decisions,
        openQuestions: source.openQuestions.isEmpty
          ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.openQuestions) : source.openQuestions,
        keyPoints: source.keyPoints.isEmpty
          ? MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.keyPoints) : source.keyPoints)
      return MeetingKnowledgeExtractor.candidates(for: source, revision: revision, lists: lists)
    }.value

    // The record is re-read after the suspension above; an edit or a deletion
    // during it must not be stored under the old revision.
    guard let current = self.meeting(id: meetingID), current.status == .ready else {
      var cancelled = job
      cancelled.cancel(.sourceMissing)
      _ = await persistJob(cancelled)
      return
    }
    let currentParts = KnowledgeSourceRevision.parts(for: current)
    guard await digest(currentParts) == revision else {
      var changed = job
      changed.fail(.sourceChanged)
      _ = await persistJob(changed)
      return
    }
    let currentSource = MeetingKnowledgeSource(meeting: current)
    let searchable = await Task.detached(priority: .utility) {
      KnowledgeEvidenceRule.normalized(currentSource.searchableText)
    }.value

    // Level 2 adds what the lists cannot: a differently worded change, an
    // answer that closes an old question, and the reason a value moved. It is
    // held back by a feature flag and a privacy check, and it never replaces
    // the deterministic pass.
    var usage: KnowledgeLevel2Usage?
    if FeatureFlags.isKnowledgeLevel2Enabled, KnowledgeLevel2Extractor.canRun(on: currentSource) {
      let earlier = KnowledgeScopeBuilder.extraction(meeting: current, meetings: meetings,
                                                      workspaceID: currentTeamID)
      let known = scopeOwnedValues(earlier)
      let level2 = await level2Knowledge(source: currentSource, meetingID: meetingID,
                                         revision: revision, knownValues: known,
                                         level1: candidates)
      candidates.append(contentsOf: level2.candidates)
      usage = level2.usage
    }

    guard !candidates.isEmpty else {
      var skipped = job
      skipped.level2 = usage
      skipped.skip()
      _ = await persistJob(skipped)
      return
    }

    let finished = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      // Re-check what the commit is about to write under: workspace, store and
      // the original itself. A permission change during extraction cancels this
      // run rather than storing a claim about a record the person protected.
      guard self.currentTeamID == nil, !self.isRestoring, self.isStoreWritable(),
            let fresh = self.meeting(id: meetingID), fresh.status == .ready else {
        var cancelled = job
        cancelled.cancel(.cancelled)
        return await self.persistJobDirect(cancelled)
      }
      let validator = KnowledgeEvidenceValidator(
        meeting: { [weak self] id in self?.meeting(id: id) },
        source: { [weak self] id in self?.source(id: id) },
        document: { [weak self] id in self?.documents.first { $0.id == id } })
      // Every evidence row is bound to the original it quotes; a candidate that
      // could not be traced never reaches storage. This is the same validator a
      // model extractor must pass.
      let allValid = candidates.allSatisfy { candidate in
        candidate.evidence.allSatisfy { evidence in
          evidence.sourceID == fresh.id && evidence.sourceRevision == revision
            && validator.validate(evidence, revision: revision, in: currentSource,
                                  normalizedSearchableText: searchable)
        }
      }
      guard allValid else {
        var failed = job
        failed.fail(.invalidOutput)
        return await self.persistJobDirect(failed)
      }

      let scope = KnowledgeScopeBuilder.extraction(meeting: fresh, meetings: self.meetings,
                                                    workspaceID: self.currentTeamID)
      let existing = scope.ownedItems(from: self.knowledgeItems)
      let plan = KnowledgeReconciler.plan(candidates: candidates, existing: existing, now: now)

      var batch = KnowledgeStore.Batch()
      batch.evidence = plan.evidence
      batch.items = plan.items
      for item in plan.updatedItems where !batch.items.contains(where: { $0.id == item.id }) {
        batch.items.append(item)
      }
      batch.events = plan.events
      batch.relationships = plan.relationships
      var completed = job
      completed.level2 = usage
      completed.succeed()
      batch.jobs = [completed]
      guard await self.writeKnowledgeBatchDirect(batch) else { return false }
      self.publish(plan, job: completed)
      return true
    }
    _ = finished
  }

  private func digest(_ parts: [String]) async -> String {
    await Task.detached(priority: .utility) {
      KnowledgeSourceRevision.digest(parts)
    }.value
  }

  /// Current values in the extraction scope, given to Level 2 as "already
  /// known" so it looks for what the local pass missed.
  private func scopeOwnedValues(_ scope: KnowledgeScope) -> [String] {
    scope.ownedItems(from: knowledgeItems).filter(\.isCurrent).map(\.currentValue)
  }

  /// One bounded semantic request per extraction. It refuses to run when the
  /// record is not allowed to leave the device, when no cloud model is chosen,
  /// when the transcript is too short to hold a change, or when this launch has
  /// already spent its calls. A failure returns nothing and leaves Level 1 in
  /// place.
  private func level2Knowledge(
    source: MeetingKnowledgeSource, meetingID: UUID, revision: String,
    knownValues: [String], level1: [KnowledgeCandidate]
  ) async -> (candidates: [KnowledgeCandidate], usage: KnowledgeLevel2Usage?) {
    guard FeatureFlags.isKnowledgeLevel2Enabled,
          KnowledgeLevel2Extractor.canRun(on: source),
          knowledgeLevel2CallsThisLaunch < 20,
          !isRestoring, currentTeamID == nil,
          let record = meeting(id: meetingID),
          RecordAccessPolicy.allows(record.effectivePrivacy, purpose: .cloudAI) else {
      return ([], nil)
    }
    let configuration = askAIConfiguration
    guard configuration.engine == .cloud, !configuration.llm.modelID.isEmpty,
          KeychainStore.string(forKey: configuration.llm.keychainAccount)?.isEmpty == false else {
      return ([], nil)
    }
    var participants: [UUID: String] = [:]
    for id in record.participantIDs ?? [] {
      if let person = person(id: id) { participants[id] = person.name }
    }
    let input = KnowledgeLevel2Extractor.Input(
      source: source, revision: revision,
      knownValues: Array((knownValues + level1.map(\.value)).prefix(60)),
      participants: participants)
    let prompt = KnowledgeLevel2Extractor.prompt(for: input)
    knowledgeLevel2CallsThisLaunch += 1
    let result = await CloudAIService.complete(
      system: prompt.system, user: prompt.user, llm: configuration.llm,
      maximumOutputTokens: KnowledgeLevel2Extractor.maximumOutputTokens,
      authorize: { [weak self] in
        guard let self, let live = self.meeting(id: meetingID) else { return false }
        return self.currentTeamID == nil && !self.isRestoring
          && RecordAccessPolicy.allows(live.effectivePrivacy, purpose: .cloudAI)
      })
    guard let text = result.text, let document = KnowledgeClaimParser.parse(text) else {
      return ([], nil)
    }
    // A privacy change during the request discards the answer rather than
    // storing knowledge derived from a record the person restricted.
    guard let live = meeting(id: meetingID),
          RecordAccessPolicy.allows(live.effectivePrivacy, purpose: .cloudAI) else {
      return ([], nil)
    }
    let claims = KnowledgeLevel2Extractor.candidates(from: document, input: input)
    let usage = KnowledgeLevel2Usage(modelID: configuration.llm.modelID,
                                     inputCharacters: prompt.system.count + prompt.user.count,
                                     outputCharacters: text.count,
                                     claimCount: claims.count, at: .now)
    return (claims, usage)
  }

  /// Publishes only what the transaction stored, so a screen opened right after
  /// the summary sees the new knowledge without a relaunch.
  private func publish(_ plan: KnowledgeReconciler.Plan, job: KnowledgeExtractionJob) {
    for item in plan.items {
      if let index = knowledgeItems.firstIndex(where: { $0.id == item.id }) {
        knowledgeItems[index] = item
      } else {
        knowledgeItems.append(item)
      }
    }
    for item in plan.updatedItems {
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
    knowledgeRelationships.append(contentsOf: plan.relationships.filter {
      !knownRelationships.contains($0.id)
    })
    jobsUpdated(job)
    knowledgeContentRevision += 1
    knowledgeIndexRevision = -1
  }

  // MARK: - Write plumbing

  private func performKnowledgeWrite<T: Sendable>(
    _ operation: @escaping @MainActor @Sendable () async -> T
  ) async -> T {
    await knowledgeWriteQueue.run(operation)
  }

  /// Writes one batch against the generation this model last saw. A refused
  /// commit reloads the layer and reports failure; it never forces a write over
  /// newer rows.
  private func writeKnowledgeBatchDirect(_ batch: KnowledgeStore.Batch) async -> Bool {
    guard !batch.isEmpty else { return true }
    let generation = knowledgeGeneration
    do {
      let next = try await KnowledgeStore.commitAsync(batch, generation: generation)
      knowledgeGeneration = next
      return true
    } catch KnowledgeStore.Failure.conflict {
      await reloadKnowledgeDirect()
      return false
    } catch {
      return false
    }
  }

  private func persistJob(_ job: KnowledgeExtractionJob) async -> Bool {
    await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.persistJobDirect(job)
    }
  }

  private func persistJobDirect(_ job: KnowledgeExtractionJob) async -> Bool {
    var batch = KnowledgeStore.Batch()
    batch.jobs = [job]
    guard await writeKnowledgeBatchDirect(batch) else { return false }
    jobsUpdated(job)
    return true
  }

  private func jobsUpdated(_ job: KnowledgeExtractionJob) {
    if let index = knowledgeJobs.firstIndex(where: { $0.key == job.key }) {
      knowledgeJobs[index] = job
    } else {
      knowledgeJobs.append(job)
    }
  }

  // MARK: - Reading and review

  /// The originals a new meeting may be compared with: those sharing a folder,
  /// or the same calendar series. Resolved from the originals only, so a shared
  /// source cannot pull a second project's knowledge into the comparison.
  func knowledgeScope(forFolder folderID: UUID) -> KnowledgeScope {
    KnowledgeScopeBuilder.folder(aiEvidenceFolderIDs(for: folderID), meetings: meetings,
                                 sources: projectSources, workspaceID: currentTeamID)
  }

  func knowledgeScope(forSeries seriesID: String) -> KnowledgeScope {
    KnowledgeScopeBuilder.series(seriesID, meetings: meetings, workspaceID: currentTeamID)
  }

  /// Creates a document from the folder's current knowledge. It never replaces
  /// an existing document: a new one is stored, so a document the person edited
  /// keeps its own revisions and is not silently overwritten.
  @discardableResult
  func saveLivingDocument(forFolder folderID: UUID, mode: LivingDocumentMode) -> MemoraDocument? {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil, !isRestoring,
          let space = space(id: folderID) else { return nil }
    let scope = knowledgeScope(forFolder: folderID)
    let items = readableKnowledge(knowledgeItems, scope: scope, purpose: .onDeviceAI)
    guard !items.isEmpty else { return nil }
    var recordTitles: [UUID: String] = [:]
    for id in scope.sourceIDs {
      if let meeting = meeting(id: id) { recordTitles[id] = meeting.displayTitle }
    }
    var peopleNames: [UUID: String] = [:]
    for item in items {
      for id in item.relatedPersonIDs {
        if let person = person(id: id) { peopleNames[id] = person.name }
      }
    }
    let relatedTasks = tasks.filter { task in
      !task.isCompleted && task.meetingID.map(scope.sourceIDs.contains) == true
    }
    let draft = LivingDocumentBuilder.make(
      mode: mode, folderName: space.name, items: items, events: knowledgeEvents,
      evidence: knowledgeEvidence, recordTitles: recordTitles, peopleNames: peopleNames,
      tasks: relatedTasks.map {
        MeetingKnowledgeTask(id: $0.id, title: $0.title,
                             assignee: $0.assignee, due: $0.dueDate)
      })
    guard !draft.isEmpty else { return nil }
    let document = MemoraDocument(
      title: draft.title, kind: .document, markdown: draft.markdown,
      spaceID: folderID, sourceRecordIDs: draft.sourceIDs)
    guard addDocument(document) else { return nil }
    return document
  }

  /// How this record differs from the one immediately before it in the same
  /// series or folder. Without an earlier record there is nothing to compare,
  /// so the diff is empty rather than claiming everything is new.
  func meetingKnowledgeDiff(for meeting: Meeting) -> MeetingKnowledgeDiff {
    let previous = earlierRecords(seriesID: meeting.calendarSeriesID,
                                  eventID: meeting.calendarEventID,
                                  title: meeting.displayTitle,
                                  folderID: meeting.folderIDs.first)
      .filter { $0.id != meeting.id && $0.createdAt < meeting.createdAt }
      .first
    guard let previous else { return MeetingKnowledgeDiff() }
    // The comparison is limited to the series' own originals; passing the whole
    // layer would let a carried question from another folder appear.
    let scopeRecords = earlierRecords(seriesID: meeting.calendarSeriesID,
                                      eventID: meeting.calendarEventID,
                                      title: meeting.displayTitle,
                                      folderID: meeting.folderIDs.first)
      .filter { $0.id == meeting.id || $0.createdAt < meeting.createdAt }
    let sourceIDs = Set(scopeRecords.map(\.id))
    let scope = KnowledgeScope(kind: .series, identifier: "diff:" + meeting.id.uuidString,
                               sourceIDs: sourceIDs, workspaceID: currentTeamID)
    let items = readableKnowledge(knowledgeItems, scope: scope, purpose: .onDeviceAI)
    var diff = MeetingKnowledgeDiffBuilder.diff(
      currentSourceIDs: [meeting.id], previousSourceIDs: [previous.id],
      currentDate: meeting.createdAt, previousDate: previous.createdAt,
      items: items, events: knowledgeEvents, evidence: knowledgeEvidence)
    let newTasks = tasks.filter { $0.meetingID == meeting.id }.map {
      MeetingKnowledgeTask(id: $0.id, title: $0.title, assignee: $0.assignee, due: $0.dueDate)
    }
    diff.changes.append(contentsOf: MeetingKnowledgeDiffBuilder.taskChanges(
      newTasks, currentMeetingID: meeting.id))
    return diff
  }

  /// The scope an Ask AI request reads. A file question sees only that record, a
  /// folder question only that folder, and a global question only the records
  /// already permitted for the request.
  func knowledgeScope(for queryScope: AIQueryScope, allowedMeetings: [Meeting]) -> KnowledgeScope {
    switch queryScope {
    case .file(let id):
      // The request names this record itself.
      return KnowledgeScopeBuilder.source(id, workspaceID: currentTeamID)
    case .space(let id):
      // The folder scope is narrowed to the records this request may read, so
      // the knowledge block never adds a record outside the selected scope.
      let folder = knowledgeScope(forFolder: id)
      let allowed = Set(allowedMeetings.map(\.id))
      return KnowledgeScope(kind: folder.kind, identifier: folder.identifier,
                            sourceIDs: folder.sourceIDs.intersection(allowed),
                            workspaceID: folder.workspaceID)
    case .global:
      return KnowledgeScopeBuilder.global(meetings: allowedMeetings, sources: projectSources,
                                          workspaceID: currentTeamID)
    }
  }

  /// Appends the knowledge block to the context and numbers its citations
  /// against the records already included. Returns the scope and items used so
  /// the caller can re-check both immediately before the request leaves.
  func appendKnowledgeContext(to built: inout AIRequestContent, question: String,
                              queryScope: AIQueryScope, allowedMeetings: [Meeting],
                              purpose: RecordAccessPolicy.Purpose,
                              characterLimit: Int) -> (scope: KnowledgeScope, itemIDs: Set<UUID>) {
    guard characterLimit > 200, isKnowledgeLoaded, !knowledgeItems.isEmpty else {
      return (.none, [])
    }
    let scope = knowledgeScope(for: queryScope, allowedMeetings: allowedMeetings)
    let readable = readableKnowledge(knowledgeItems, scope: scope, purpose: purpose)
    guard !readable.isEmpty else { return (scope, []) }
    let words = Set(Self.questionWords(in: question))
    let lines = KnowledgeContextBuilder.lines(items: readable, events: knowledgeEvents,
                                              evidence: knowledgeEvidence, questionWords: words)
    guard !lines.isEmpty else { return (scope, []) }

    var numberBySource: [UUID: Int] = [:]
    for (index, source) in built.sources.enumerated() {
      numberBySource[source.meetingID] = index + 1
    }
    var nextNumber = built.sources.count + 1
    var added: [AIChatSource] = []
    var rendered: [String] = []
    var itemIDs: Set<UUID> = []

    for line in lines {
      var marker: String?
      for evidence in line.evidence {
        if let number = numberBySource[evidence.sourceID] {
          marker = "【資料\(number)】"
          break
        }
        guard let record = meeting(id: evidence.sourceID) else { continue }
        numberBySource[evidence.sourceID] = nextNumber
        nextNumber += 1
        marker = "【資料\(numberBySource[evidence.sourceID]!)】"
        added.append(AIChatSource(
          meetingID: record.id, title: record.displayTitle,
          excerpts: [AIChatSource.Excerpt(text: evidence.excerpt,
                                          start: max(0, evidence.audioStartTime ?? 0))]))
        break
      }
      guard marker != nil else { continue }
      rendered.append(KnowledgeContextBuilder.renderLine(line, citation: marker))
      if let itemID = line.itemID { itemIDs.insert(itemID) }
    }
    guard !rendered.isEmpty else { return (scope, []) }

    let block = "\n\n" + KnowledgeContextBuilder.header + "\n" + rendered.joined(separator: "\n")
    // A block that does not fit the remaining budget is not sent at all rather
    // than truncating the records that were already selected.
    guard block.count <= characterLimit else { return (scope, []) }
    built.context += block
    built.sources += added
    return (scope, itemIDs)
  }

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

  /// A read failure or a bounded layer is reported to the person instead of
  /// looking like an empty folder with nothing to show.
  var knowledgeStatusNotice: String? {
    if knowledgeLoadFailed {
      return "知識を読み込めませんでした。記録はそのまま残っています。"
    }
    if knowledgeUnreadableRows > 0 {
      return "一部の知識データを読み込めませんでした（\(knowledgeUnreadableRows)件）。"
    }
    if knowledgeTruncatedRows > 0 {
      return "知識データが上限に達したため、一部のみ表示しています。"
    }
    return nil
  }

  func knowledgeItems(inFolderIDs folderIDs: Set<UUID>) -> [KnowledgeItem] {
    knowledgeItems(in: KnowledgeScopeBuilder.folder(folderIDs, meetings: meetings,
                                                     sources: projectSources,
                                                     workspaceID: currentTeamID))
  }

  /// Items supported by an original inside the scope. The index makes a folder
  /// read proportional to the folder, not to the whole layer.
  func knowledgeItems(in scope: KnowledgeScope) -> [KnowledgeItem] {
    guard !scope.isEmpty else { return [] }
    rebuildKnowledgeIndexIfNeeded()
    var ids: Set<UUID> = []
    for sourceID in scope.sourceIDs {
      ids.formUnion(knowledgeItemsBySource[sourceID] ?? [])
    }
    guard !ids.isEmpty else { return [] }
    return knowledgeItems.filter { ids.contains($0.id) && scope.allows($0) }
  }

  private func rebuildKnowledgeIndexIfNeeded() {
    guard knowledgeIndexRevision != knowledgeContentRevision else { return }
    var index: [UUID: Set<UUID>] = [:]
    index.reserveCapacity(knowledgeItems.count)
    for item in knowledgeItems {
      for sourceID in item.sourceIDs {
        index[sourceID, default: []].insert(item.id)
      }
    }
    knowledgeItemsBySource = index
    knowledgeIndexRevision = knowledgeContentRevision
  }

  func knowledgeProjection(forFolder folderID: UUID) -> KnowledgeProjection {
    knowledgeProjection(for: knowledgeScope(forFolder: folderID))
  }

  func knowledgeProjection(for scope: KnowledgeScope) -> KnowledgeProjection {
    var evidenceByID: [UUID: KnowledgeEvidence] = [:]
    for evidence in knowledgeEvidence { evidenceByID[evidence.id] = evidence }
    return KnowledgeProjection.make(items: knowledgeItems(in: scope), events: knowledgeEvents,
                                    scope: scope, evidenceByID: evidenceByID)
  }

  /// Resolves the privacy of the original an evidence row points at. A missing
  /// original returns nil, which denies external purposes. A document has no
  /// external-send permission of its own, so it stays local.
  func knowledgePrivacy(for evidence: KnowledgeEvidence) -> RecordPrivacy? {
    switch evidence.sourceType {
    case .meeting: meeting(id: evidence.sourceID)?.effectivePrivacy
    case .source: source(id: evidence.sourceID)?.privacy
    case .document: nil
    case .task, .person: nil
    }
  }

  /// Items the current workspace may read for `purpose`. Every evidence row has
  /// to resolve and every original has to allow the purpose; a missing row is a
  /// refusal, not a smaller evidence set.
  func readableKnowledge(_ items: [KnowledgeItem], scope: KnowledgeScope? = nil,
                         purpose: RecordAccessPolicy.Purpose) -> [KnowledgeItem] {
    KnowledgeAccessPolicy.readable(items, snapshot: knowledgeSnapshot, scope: scope,
                                   purpose: purpose, workspaceID: currentTeamID) { [weak self] evidence in
      self?.knowledgePrivacy(for: evidence)
    }
  }

  /// The agent's window into the layer. It reads only within the request's
  /// scope and only what still allows the purpose, keeps a proposal labelled as
  /// a proposal, and cites the original each line came from.
  func readKnowledgeTool(_ call: AgentToolCall, messageID: UUID,
                         scope queryScope: AIChatScope,
                         purpose: RecordAccessPolicy.Purpose,
                         compact: Bool) -> AgentToolOutcome {
    guard isKnowledgeLoaded, !knowledgeLoadFailed else {
      return AgentToolOutcome(text: "知識はまだ準備できていません。記録はそのまま読めます。", isError: true)
    }
    let permitted = Self.meetings(in: queryScope, from: meetings)
      .filter { RecordAccessPolicy.allows($0.effectivePrivacy, purpose: purpose) }
    let scope = KnowledgeScope(kind: .global, identifier: "agent",
                               sourceIDs: Set(permitted.map(\.id)),
                               workspaceID: currentTeamID)
    var items = readableKnowledge(knowledgeItems, scope: scope, purpose: purpose)
    let kindValue = call.string("kind")
    if let kind = KnowledgeKind(rawValue: kindValue) {
      items = items.filter { $0.kind == kind }
    }
    let terms = Self.questionWords(in: call.string("query"))
    func score(_ item: KnowledgeItem) -> Int {
      guard !terms.isEmpty else { return 0 }
      let text = item.subject + " " + item.currentValue
      return terms.reduce(0) { $0 + (text.localizedCaseInsensitiveContains($1) ? 1 : 0) }
    }
    let visible = items.filter(\.isCurrent)
      .sorted { lhs, rhs in
        let left = score(lhs), right = score(rhs)
        if left != right { return left > right }
        return lhs.effectiveAt > rhs.effectiveAt
      }
      .prefix(compact ? 8 : 20)

    var lines: [String] = []
    var references: [RecordPrivacyTarget] = []
    var seenReferences: Set<RecordPrivacyTarget> = []
    for item in visible {
      let evidence = knowledgeEvidence.first { row in
        item.evidenceIDs.contains(row.id) && row.sourceType == .meeting
          && permitted.contains(where: { $0.id == row.sourceID })
      }
      var line: String
      switch item.status {
      case .proposed:
        line = "id=\(item.id) 変更候補「\(item.subject)」: \(item.currentValue)（まだ確定していません）"
      case .unresolved:
        line = "id=\(item.id) 未解決「\(item.subject)」: \(item.currentValue)"
      case .disputed:
        line = "id=\(item.id) 要確認「\(item.subject)」: \(item.currentValue)"
      default:
        line = "id=\(item.id) \(item.kind.label)「\(item.subject)」: \(item.currentValue)"
      }
      if let evidence {
        line += " " + AnswerSourceCitation.marker(for: .record(.meeting(evidence.sourceID)))
        let target = RecordPrivacyTarget.meeting(evidence.sourceID)
        if seenReferences.insert(target).inserted { references.append(target) }
      }
      lines.append(line)
    }
    if call.bool("include_history"), !compact {
      let ids = Set(visible.map(\.id))
      let events = knowledgeEvents.filter { ids.contains($0.knowledgeItemID) }
        .sorted { $0.effectiveAt > $1.effectiveAt }
        .prefix(12)
      for event in events where event.previousValue != nil {
        var line = "履歴 \(event.eventType.label): \(event.previousValue ?? "") → \(event.newValue ?? "")"
        if let reason = event.reason, !reason.isEmpty { line += "（理由: \(reason)）" }
        lines.append(line)
      }
    }

    let step = beginAgentStep(AgentStep(icon: .brain, title: "知識を確認"), on: messageID)
    if purpose == .onDeviceAI {
      recordArtifactReads(references, messageID: messageID)
      markCloudProvenanceIncomplete(messageID)
    } else {
      recordCloudReads(references, messageID: messageID)
    }
    finishAgentStep(step, on: messageID, state: .done, detail: "根拠のある項目のみ")
    guard !lines.isEmpty else {
      return AgentToolOutcome(text: "この範囲に該当する知識はまだありません。", isError: false)
    }
    return AgentToolOutcome(text: String(lines.joined(separator: "\n")
      .prefix(compact ? 4_000 : 16_000)))
  }

  @discardableResult
  func confirmKnowledge(_ id: UUID) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    return await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.commitKnowledgePlanDirect(
        KnowledgeReconciler.confirm(itemID: id, in: self.knowledgeSnapshot))
    }
  }

  @discardableResult
  func rejectKnowledge(_ id: UUID) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    return await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.commitKnowledgePlanDirect(
        KnowledgeReconciler.reject(itemID: id, in: self.knowledgeSnapshot))
    }
  }

  @discardableResult
  func correctKnowledge(_ id: UUID, value: String, subject: String? = nil) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    return await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.commitKnowledgePlanDirect(
        KnowledgeReconciler.correct(itemID: id, value: value, subject: subject,
                                    in: self.knowledgeSnapshot))
    }
  }

  /// Runs inside the write queue: the plan was made from the rows this turn
  /// will publish, so nothing can change between the two.
  private func commitKnowledgePlanDirect(_ plan: KnowledgeReconciler.Plan) async -> Bool {
    guard !plan.items.isEmpty || !plan.updatedItems.isEmpty || !plan.events.isEmpty else {
      return false
    }
    var batch = KnowledgeStore.Batch()
    batch.items = plan.items
    for item in plan.updatedItems where !batch.items.contains(where: { $0.id == item.id }) {
      batch.items.append(item)
    }
    batch.events = plan.events
    batch.relationships = plan.relationships
    guard await writeKnowledgeBatchDirect(batch) else { return false }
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
    knowledgeContentRevision += 1
    knowledgeIndexRevision = -1
    return true
  }

  // MARK: - Invalidation

  /// A changed original marks its knowledge disputed until the new revision has
  /// been extracted. Called only at sites that really changed what extraction
  /// read, never for a folder move or a rename.
  func invalidateKnowledge(forMeeting meetingID: UUID) async {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil,
          let meeting = meeting(id: meetingID) else { return }
    let parts = KnowledgeSourceRevision.parts(for: meeting)
    let revision = await digest(parts)
    let invalidated = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      let plan = KnowledgeInvalidation.sourceChanged(sourceID: meetingID,
                                                     currentRevision: revision,
                                                     snapshot: self.knowledgeSnapshot)
      guard !plan.updatedItems.isEmpty || !plan.events.isEmpty else { return true }
      var batch = KnowledgeStore.Batch()
      batch.items = plan.updatedItems
      batch.events = plan.events
      guard await self.writeKnowledgeBatchDirect(batch) else { return false }
      for item in plan.updatedItems {
        if let index = self.knowledgeItems.firstIndex(where: { $0.id == item.id }) {
          self.knowledgeItems[index] = item
        }
      }
      self.knowledgeEvents.append(contentsOf: plan.events)
      self.knowledgeContentRevision += 1
      self.knowledgeIndexRevision = -1
      return true
    }
    if invalidated {
      scheduleKnowledgeExtraction(meetingID: meetingID)
    }
  }

  /// Called from the delete path after the record is gone, so no knowledge is
  /// left pointing at a missing original and no queued request survives it.
  func removeKnowledge(forMeeting meetingID: UUID) async {
    guard isKnowledgeLoaded else { return }
    _ = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      let plan = KnowledgeInvalidation.sourceDeleted(sourceID: meetingID,
                                                     snapshot: self.knowledgeSnapshot)
      var batch = KnowledgeStore.Batch()
      batch.items = plan.updatedItems
      batch.events = plan.events
      batch.removedItemIDs = plan.removedItemIDs
      batch.removedEvidenceIDs = plan.removedEvidenceIDs
      batch.removedEventIDs = plan.removedEventIDs
      batch.removedRelationshipIDs = plan.removedRelationshipIDs
      batch.removedJobKeys = plan.removedJobKeys
      guard !batch.isEmpty else { return true }
      guard await self.writeKnowledgeBatchDirect(batch) else { return false }
      let removed = Set(plan.removedItemIDs)
      let removedEvidence = Set(plan.removedEvidenceIDs)
      let removedEvents = Set(plan.removedEventIDs)
      let removedRelationships = Set(plan.removedRelationshipIDs)
      let removedJobs = Set(plan.removedJobKeys)
      self.knowledgeItems.removeAll { removed.contains($0.id) }
      self.knowledgeEvidence.removeAll { removedEvidence.contains($0.id) }
      self.knowledgeEvents.removeAll { removedEvents.contains($0.id) }
      self.knowledgeRelationships.removeAll { removedRelationships.contains($0.id) }
      self.knowledgeJobs.removeAll { removedJobs.contains($0.key) }
      for item in plan.updatedItems {
        if let index = self.knowledgeItems.firstIndex(where: { $0.id == item.id }) {
          self.knowledgeItems[index] = item
        }
      }
      self.knowledgeEvents.append(contentsOf: plan.events)
      self.knowledgeContentRevision += 1
      self.knowledgeIndexRevision = -1
      return true
    }
  }

  /// Replaces the layer from a restored backup. Nothing resumes automatically;
  /// the caller decides which originals to extract again. The generation is
  /// re-read because the restore wrote rows without going through this model.
  func installKnowledge(from snapshot: KnowledgeSnapshot) {
    let sanitized = snapshot.sanitized()
    publishKnowledge(sanitized, unreadable: 0, truncated: 0,
                     generation: (try? KnowledgeStore.generation()) ?? knowledgeGeneration)
    isKnowledgeLoaded = true
  }
}
