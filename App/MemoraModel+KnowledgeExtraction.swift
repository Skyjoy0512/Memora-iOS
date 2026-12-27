import Foundation

// Knowledge extraction and the writes it produces. Meetings and imported
// sources share the job, the reconciler and the transaction; each reads its own
// original.
extension MemoraModel {
  // MARK: - Extraction

  /// One original at a time, as the initial implementation: recording,
  /// transcription and summary keep their room. Parsing, hashing, candidate
  /// building and evidence checks run off the main actor; only the plan against
  /// the current rows, the commit and the publish run on it.
  /// The queue's single entry point. Each original has its own read, but they
  /// share the job, the reconciler and the transaction.
  func extractKnowledge(_ work: KnowledgeWork) async {
    switch work.sourceType {
    case .meeting:
      await extractMeetingKnowledge(meetingID: work.sourceID)
    case .source:
      await extractSourceKnowledge(sourceID: work.sourceID)
    case .document, .task, .person:
      break
    }
  }

  func extractMeetingKnowledge(meetingID: UUID) async {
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
      let plan = KnowledgeReconciler.plan(candidates: candidates, existing: existing,
                                          evidence: self.knowledgeEvidence, now: now)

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

  func digest(_ parts: [String]) async -> String {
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
      system: prompt.system, user: prompt.user, llm: configuration.llm, entry: .knowledge,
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

  func performKnowledgeWrite<T: Sendable>(
    _ operation: @escaping @MainActor @Sendable () async -> T
  ) async -> T {
    await knowledgeWriteQueue.run(operation)
  }

  /// Writes one batch against the generation this model last saw. A refused
  /// commit reloads the layer and reports failure; it never forces a write over
  /// newer rows.
  func writeKnowledgeBatchDirect(_ batch: KnowledgeStore.Batch) async -> Bool {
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

  func persistJob(_ job: KnowledgeExtractionJob) async -> Bool {
    await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      return await self.persistJobDirect(job)
    }
  }

  func persistJobDirect(_ job: KnowledgeExtractionJob) async -> Bool {
    var batch = KnowledgeStore.Batch()
    batch.jobs = [job]
    guard await writeKnowledgeBatchDirect(batch) else { return false }
    jobsUpdated(job)
    return true
  }

  func jobsUpdated(_ job: KnowledgeExtractionJob) {
    if let index = knowledgeJobs.firstIndex(where: { $0.key == job.key }) {
      knowledgeJobs[index] = job
    } else {
      knowledgeJobs.append(job)
    }
  }

  // MARK: - Imported sources

  /// One source at a time. The source's own summary supplies the structured
  /// facts; its extracted passages supply the quotes. A fact whose citation
  /// does not resolve to a real passage is dropped, and a web page or video can
  /// never state the project's decision on the project's behalf.
  func extractSourceKnowledge(sourceID: UUID) async {
    guard isKnowledgeLoaded, currentTeamID == nil, !isRestoring, isStoreWritable(),
          let source = source(id: sourceID),
          let reference = source.extractedTextReference,
          let kind = ProjectSourceKnowledgeKind(rawValue: source.kind.rawValue),
          source.summaryKnowledge != nil || kind == .note else { return }

    let now = Date.now
    let version = KnowledgeLayer.extractionVersion
    let revision = KnowledgeSourceRevision.source(source)
    let summaryKnowledge = source.summaryKnowledge
    let fingerprint = source.contentFingerprint
    let createdAt = source.createdAt

    var job = knowledgeJobs.first {
      $0.matches(sourceType: .source, sourceID: sourceID, sourceRevision: revision,
                 extractionVersion: version)
    } ?? KnowledgeExtractionJob(sourceType: .source, sourceID: sourceID,
                                sourceRevision: revision, extractionVersion: version,
                                requestedAt: now)
    guard job.state != .succeeded, job.canStart(at: now) else { return }
    guard job.start(at: now) else { return }
    guard await persistJob(job) else { return }

    let blocks: [ProjectSourceText]
    do {
      blocks = try await ProjectSourceTextReader.readAsync(reference)
    } catch {
      var failed = job
      failed.fail(.storage)
      _ = await persistJob(failed)
      return
    }
    guard !blocks.isEmpty,
          blocks.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
      var skipped = job
      skipped.skip()
      _ = await persistJob(skipped)
      return
    }

    // The source may have been replaced while its text was read.
    guard let current = self.source(id: sourceID),
          current.extractedTextReference == reference,
          KnowledgeSourceRevision.source(current) == revision else {
      var changed = job
      changed.fail(.sourceChanged)
      _ = await persistJob(changed)
      return
    }

    // A note may carry its own explicit lists; a summary is not required for
    // the person's own note, but a summary is preferred when it exists.
    var lists: ProjectSourceKnowledgeInput.Lists?
    if kind == .note, summaryKnowledge == nil {
      let text = blocks.map(\.text).joined(separator: "\n")
      let parsed = SummaryResponseParser.parse(text)
      lists = ProjectSourceKnowledgeInput.Lists(
        decisions: MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.decisions),
        openQuestions: MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.openQuestions),
        keyPoints: MeetingKnowledgeExtractor.cleanedSummaryItems(parsed.keyPoints))
    }
    let input = ProjectSourceKnowledgeInput(
      sourceID: sourceID, kind: kind, createdAt: createdAt,
      revision: revision, fingerprint: fingerprint,
      blocks: blocks, knowledge: summaryKnowledge, lists: lists)
    let candidates = await Task.detached(priority: .utility) {
      ProjectSourceKnowledgeExtractor.candidates(for: input)
    }.value

    guard !candidates.isEmpty else {
      var skipped = job
      skipped.skip()
      _ = await persistJob(skipped)
      return
    }

    let finished = await performKnowledgeWrite { [weak self] in
      guard let self else { return false }
      guard self.currentTeamID == nil, !self.isRestoring, self.isStoreWritable(),
            let fresh = self.source(id: sourceID),
            fresh.extractedTextReference == reference,
            KnowledgeSourceRevision.source(fresh) == revision else {
        var cancelled = job
        cancelled.cancel(.sourceMissing)
        return await self.persistJobDirect(cancelled)
      }
      let validator = KnowledgeEvidenceValidator(
        meeting: { [weak self] id in self?.meeting(id: id) },
        source: { [weak self] id in self?.source(id: id) },
        document: { [weak self] id in self?.documents.first { $0.id == id } })
      let allValid = candidates.allSatisfy { candidate in
        candidate.evidence.allSatisfy { evidence in
          evidence.sourceID == sourceID && evidence.sourceRevision == revision
            && validator.validate(evidence, revision: revision, source: fresh, blocks: blocks)
        }
      }
      guard allValid else {
        var failed = job
        failed.fail(.invalidOutput)
        return await self.persistJobDirect(failed)
      }

      // A source is compared with the folder it lives in, like a meeting. An
      // unfiled source is compared only with itself.
      let folderIDs = Set(fresh.folderIDs)
      let scope: KnowledgeScope
      if let folderID = folderIDs.first {
        scope = KnowledgeScopeBuilder.folder(self.aiEvidenceFolderIDs(for: folderID),
                                             meetings: self.meetings,
                                             sources: self.projectSources,
                                             workspaceID: self.currentTeamID)
      } else {
        scope = KnowledgeScope(kind: .source, identifier: "source:" + sourceID.uuidString,
                               sourceIDs: [sourceID], workspaceID: self.currentTeamID)
      }
      let existing = scope.ownedItems(from: self.knowledgeItems)
      let plan = KnowledgeReconciler.plan(candidates: candidates, existing: existing,
                                          evidence: self.knowledgeEvidence, now: now)

      var batch = KnowledgeStore.Batch()
      batch.evidence = plan.evidence
      batch.items = plan.items
      for item in plan.updatedItems where !batch.items.contains(where: { $0.id == item.id }) {
        batch.items.append(item)
      }
      batch.events = plan.events
      batch.relationships = plan.relationships
      var completed = job
      completed.level2 = nil
      completed.succeed()
      batch.jobs = [completed]
      guard await self.writeKnowledgeBatchDirect(batch) else { return false }
      self.publish(plan, job: completed)
      return true
    }
    _ = finished
  }

}
