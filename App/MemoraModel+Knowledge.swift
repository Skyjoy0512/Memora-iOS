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
    let deferred = pendingKnowledgeWork
    pendingKnowledgeWork = []
    for work in deferred {
      enqueueKnowledgeExtraction(sourceType: work.sourceType, sourceID: work.sourceID)
    }
    await pruneKnowledgeJobs()
    resumeInterruptedKnowledgeJobs()
  }

  /// Replaces the in-memory layer from storage. Called after a refused commit,
  /// where the pen was already lifted: it never runs inside the write queue.
  func reloadKnowledgeDirect() async {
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
      guard knowledgeOriginalExists(sourceType: job.sourceType, sourceID: job.sourceID) else {
        continue
      }
      switch job.state {
      case .running:
        guard job.canStart(at: now) else { continue }
      case .pending:
        break
      case .failed, .succeeded, .skipped, .cancelled:
        continue
      }
      guard seen.insert(job.key).inserted else { continue }
      enqueueKnowledgeExtraction(sourceType: job.sourceType, sourceID: job.sourceID)
    }
  }

  private func knowledgeOriginalExists(sourceType: KnowledgeSourceType, sourceID: UUID) -> Bool {
    switch sourceType {
    case .meeting: meeting(id: sourceID) != nil
    case .source: source(id: sourceID) != nil
    case .document: documents.contains { $0.id == sourceID }
    case .task, .person: false
    }
  }

  /// Drops the history a person would no longer consult and every request for a
  /// record that no longer exists. Runs after load; never removes live work.
  func pruneKnowledgeJobs() async {
    let validMeetings = Set(meetings.map(\.id))
    let validSources = Set(projectSources.map(\.id))
    let plan = KnowledgeStore.prune(knowledgeJobs, validMeetingIDs: validMeetings,
                                    validSourceIDs: validSources)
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
    knowledgeSourceChanged(sourceType: .meeting, sourceID: meetingID)
  }

  /// Called after a source is stored. Only a change to what extraction reads
  /// asks for a re-read; a folder move, a rename or a privacy edit does not.
  func sourceKnowledgeChanged(previous: ProjectSource, current: ProjectSource) {
    guard KnowledgeSourceRevision.source(previous) != KnowledgeSourceRevision.source(current) else {
      return
    }
    knowledgeSourceChanged(sourceID: current.id)
  }

  /// A source's text or fingerprint changed, or its summary became ready. A
  /// summary change does not alter the revision, so this is also the way to
  /// queue the first extraction after a summary is stored.
  func knowledgeSourceChanged(sourceID: UUID) {
    knowledgeSourceChanged(sourceType: .source, sourceID: sourceID)
  }

  private func knowledgeSourceChanged(sourceType: KnowledgeSourceType, sourceID: UUID) {
    guard currentTeamID == nil, !isRestoring else { return }
    guard isKnowledgeLoaded else {
      // A summary can finish while the layer is still loading. Keep it for the
      // end of the load instead of silently skipping the record.
      let work = KnowledgeWork(sourceType: sourceType, sourceID: sourceID)
      if !pendingKnowledgeWork.contains(work) {
        pendingKnowledgeWork.append(work)
      }
      return
    }
    Task { await invalidateKnowledge(sourceType: sourceType, sourceID: sourceID) }
  }

  func scheduleKnowledgeExtraction(meetingID: UUID) {
    guard isKnowledgeLoaded, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let meeting = meeting(id: meetingID), meeting.status == .ready else { return }
    enqueueKnowledgeExtraction(sourceType: .meeting, sourceID: meetingID)
  }

  func scheduleKnowledgeExtraction(sourceID: UUID) {
    guard currentTeamID == nil, !isRestoring else { return }
    // A note can be saved before the layer loads; keep it for the end of the
    // load instead of dropping the request.
    guard isKnowledgeLoaded else {
      let work = KnowledgeWork(sourceType: .source, sourceID: sourceID)
      if !pendingKnowledgeWork.contains(work) { pendingKnowledgeWork.append(work) }
      return
    }
    guard isStoreWritable(), let source = source(id: sourceID) else { return }
    guard source.summaryKnowledge != nil || source.kind == .note else { return }
    enqueueKnowledgeExtraction(sourceType: .source, sourceID: sourceID)
  }

  private func enqueueKnowledgeExtraction(sourceType: KnowledgeSourceType, sourceID: UUID) {
    let work = KnowledgeWork(sourceType: sourceType, sourceID: sourceID)
    guard !pendingKnowledgeWork.contains(work) else { return }
    pendingKnowledgeWork.append(work)
    guard !knowledgeExtractionIsRunning else { return }
    knowledgeExtractionIsRunning = true
    Task { @MainActor in
      defer { knowledgeExtractionIsRunning = false }
      while let next = pendingKnowledgeWork.first {
        pendingKnowledgeWork.removeFirst()
        await extractKnowledge(next)
      }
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
    let pack = knowledgeContextPack(scope: scope, question: "", purpose: .onDeviceAI)
    let items = pack.items
    guard !items.isEmpty, pack.isCurrent(at: knowledgeContentRevision) else { return nil }
    var recordTitles: [UUID: String] = [:]
    for id in scope.sourceIDs {
      if let meeting = meeting(id: id) { recordTitles[id] = meeting.displayTitle }
      else if let source = source(id: id) { recordTitles[id] = source.title }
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
      mode: mode, folderName: space.name, items: items, events: pack.events,
      evidence: pack.evidence, recordTitles: recordTitles, peopleNames: peopleNames,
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

  /// Whether the layer holds a change worth pointing out on the empty Ask AI
  /// screen: a pending proposal, or an update/resolution/reopen in the last two
  /// weeks. Only items the current workspace can read count.
  var hasRecentKnowledgeChanges: Bool {
    guard isKnowledgeLoaded, !knowledgeLoadFailed else { return false }
    let readable = readableKnowledge(knowledgeItems, purpose: .onDeviceAI)
    guard !readable.isEmpty else { return false }
    if readable.contains(where: { $0.isCurrent && $0.status == .proposed }) { return true }
    let ids = Set(readable.map(\.id))
    let cutoff = Date.now.addingTimeInterval(-14 * 24 * 60 * 60)
    return knowledgeEvents.contains { event in
      event.effectiveAt >= cutoff && ids.contains(event.knowledgeItemID)
        && [.contradicted, .updated, .resolved, .reopened].contains(event.eventType)
    }
  }

  /// Stages the knowledge suggestion in the composer. It never sends.
  @discardableResult
  func selectKnowledgeSuggestion() -> Bool {
    guard aiMessages.isEmpty, !isAIChatResponding,
          composerDraft.isEmpty, composerAttachment == nil,
          hasRecentKnowledgeChanges else { return false }
    composerDraft = AgentPromptSuggestion.knowledge.prompt
    composerFocusRequest = UUID()
    return true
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
    case .global, .journal:
      return KnowledgeScopeBuilder.global(meetings: allowedMeetings, sources: projectSources,
                                          workspaceID: currentTeamID)
    }
  }

  /// The one selection Ask AI, generated documents and folder agents read. The
  /// pack keeps its revision so a caller can refuse it after the layer moved.
  func knowledgeContextPack(scope: KnowledgeScope, question: String,
                            purpose: RecordAccessPolicy.Purpose,
                            items: [KnowledgeItem]? = nil) -> KnowledgeContextPack {
    let readable = readableKnowledge(items ?? knowledgeItems, scope: scope,
                                     purpose: purpose)
    return KnowledgeContextPackBuilder.make(
      items: readable, events: knowledgeEvents, evidence: knowledgeEvidence,
      scope: scope, questionWords: Set(Self.questionWords(in: question)),
      revision: knowledgeContentRevision)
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
    let pack = knowledgeContextPack(scope: scope, question: question, purpose: purpose)
    guard pack.isCurrent(at: knowledgeContentRevision) else { return (scope, []) }
    let lines = pack.lines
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
    for source in projectSources where source.folderIDs.contains(where: folderIDs.contains)
      && (source.summaryKnowledge != nil || source.kind == .note)
      && source.extractedTextReference != nil {
      let revision = KnowledgeSourceRevision.source(source)
      if knowledgeJobs.contains(where: {
        $0.sourceType == .source && $0.sourceID == source.id && $0.sourceRevision == revision
          && $0.extractionVersion == KnowledgeLayer.extractionVersion && $0.state == .succeeded
      }) { continue }
      scheduleKnowledgeExtraction(sourceID: source.id)
      queued += 1
    }
    return queued
  }

  /// Whether the folder has any record or source old enough to extract from.
  func canBuildKnowledge(forFolder folderID: UUID) -> Bool {
    let folderIDs = aiEvidenceFolderIDs(for: folderID)
    return meetings.contains { record in
      record.status == .ready && record.folderIDs.contains(where: folderIDs.contains)
        && !record.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    } || projectSources.contains { source in
      source.folderIDs.contains(where: folderIDs.contains)
        && (source.summaryKnowledge != nil || source.kind == .note)
        && source.extractedTextReference != nil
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
    access(keyPath: \.knowledgeItems)
    access(keyPath: \.knowledgeEvidence)
    access(keyPath: \.knowledgeEvents)
    let revision = knowledgeContentRevision
    let evidenceByID: [UUID: KnowledgeEvidence]
    if let cached = knowledgeEvidenceByIDCache, cached.revision == revision {
      evidenceByID = cached.values
    } else {
      let startedAt = Date()
      var values: [UUID: KnowledgeEvidence] = [:]
      for evidence in knowledgeEvidence { values[evidence.id] = evidence }
      #if canImport(UIKit)
      PerformanceLog.recordFromAnyThread(
        "知識（根拠辞書）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: knowledgeEvidence.count
      )
      #endif
      knowledgeEvidenceByIDCache = (revision: revision, values: values)
      evidenceByID = values
    }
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
      .filter { meeting in
        guard let folderID = agentPluginPolicies[messageID]?.folderID else { return true }
        return meeting.folderIDs.contains(where: aiEvidenceFolderIDs(for: folderID).contains)
      }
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

    let step = beginAgentStep(AgentStep(icon: .checklist, title: "決定を確認"), on: messageID)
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

  @discardableResult
  func restoreKnowledge(_ id: UUID) async -> Bool {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return false }
    return await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.commitKnowledgePlanDirect(
        KnowledgeReconciler.restoreRejected(itemID: id, in: self.knowledgeSnapshot))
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
    guard let meeting = meeting(id: meetingID) else { return }
    let revision = await digest(KnowledgeSourceRevision.parts(for: meeting))
    await invalidateKnowledge(sourceType: .meeting, sourceID: meetingID, revision: revision)
  }

  func invalidateKnowledge(sourceType: KnowledgeSourceType, sourceID: UUID) async {
    guard isKnowledgeLoaded, isStoreWritable(), currentTeamID == nil else { return }
    let revision: String
    switch sourceType {
    case .meeting:
      guard let meeting = meeting(id: sourceID) else { return }
      revision = await digest(KnowledgeSourceRevision.parts(for: meeting))
    case .source:
      guard let source = source(id: sourceID) else { return }
      revision = KnowledgeSourceRevision.source(source)
    case .document, .task, .person:
      return
    }
    await invalidateKnowledge(sourceType: sourceType, sourceID: sourceID, revision: revision)
  }

  private func invalidateKnowledge(sourceType: KnowledgeSourceType, sourceID: UUID,
                                   revision: String) async {
    let invalidated = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      let plan = KnowledgeInvalidation.sourceChanged(sourceID: sourceID,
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
    guard invalidated else { return }
    switch sourceType {
    case .meeting:
      scheduleKnowledgeExtraction(meetingID: sourceID)
    case .source:
      scheduleKnowledgeExtraction(sourceID: sourceID)
    case .document, .task, .person:
      break
    }
  }

  /// Called from the delete path after the record is gone, so no knowledge is
  /// left pointing at a missing original and no queued request survives it.
  func removeKnowledge(forMeeting meetingID: UUID) async {
    await removeKnowledge(sourceID: meetingID)
  }

  func removeKnowledge(forSource sourceID: UUID) async {
    await removeKnowledge(sourceID: sourceID)
  }

  private func removeKnowledge(sourceID: UUID) async {
    // A deletion can happen before the layer has loaded. Read it first rather
    // than leaving rows that point at an original that no longer exists.
    if !isKnowledgeLoaded {
      await loadKnowledge()
    }
    guard isKnowledgeLoaded else { return }
    _ = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      let plan = KnowledgeInvalidation.sourceDeleted(sourceID: sourceID,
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
