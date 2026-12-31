import Foundation

extension MemoraModel {
  /// Rewrites the summary from the real transcript with the chosen template,
  /// then files its decisions, open questions and key points on the record and
  /// its actions in the tasks tab. Nothing is invented: when no engine can
  /// answer, the record says so and keeps whatever the person had.
  ///
  /// `configuration` is the AI chosen in the summary sheet; without one, the
  /// settings engine is used.
  @discardableResult
  func generateSummary(
    _ id: UUID,
    choice: SummaryTemplateChoice,
    configuration: (engine: AIEngine, llm: LLMSelection)? = nil,
    automaticallySelect: Bool = false,
    useCaseID: String? = nil,
    preferences: SummaryPreferences? = nil,
    submission: SummarySubmissionIntent? = nil,
    pendingJob: PendingSummaryJob? = nil
  ) -> Bool {
    guard let meeting = meeting(id: id), !meeting.transcript.isEmpty,
          currentTeamID == nil, !speakerAnalysisIDs.contains(id), !processing.isActive(id),
          !isRestoring, isStoreWritable() else { return false }
    let mode = summaryMode(for: meeting)
    let suggestedTemplateID = automaticSummaryChoice(for: meeting, useCaseID: useCaseID).id
    guard meeting.transcript.contains(where: { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) else {
      announce("要約できる文字起こしがありません。原文を確認してください。")
      return false
    }
    let workspaceGeneration = aiWorkspaceGeneration
    let configurationIdentity = summaryConfigurationIdentity
    let selectedEngine = configuration?.engine ?? settingsAIConfiguration.engine
    let effectiveEngine = AIEngineService.effectiveEngine(selectedEngine)
    let usesCloud = effectiveEngine == .cloud || effectiveEngine == .memora
    let llm = configuration?.llm ?? settingsAIConfiguration.llm
    let explicitSubmission = pendingJob == nil && submission?.matches(meetingID: id,
      fingerprint: SummaryJobFingerprint.make(meeting), workspace: workspaceGeneration,
      engine: selectedEngine, llm: llm) == true
    if submission != nil && !explicitSubmission { return false }
    if effectiveEngine == .cloud || effectiveEngine == .memora {
      guard RecordAccessPolicy.allowsSummary(meeting.effectivePrivacy, userInitiated: explicitSubmission) else {
        announce(RecordAccessPolicy.refusal)
        return false
      }
    }

    if let submission, !submission.consume() { return false }
    let startedAt = Date()
    var input = MeetingSummaryInput(
      title: meeting.displayTitle,
      date: meeting.createdAt,
      duration: meeting.duration,
      participantNames: usesCloud ? [] : (meeting.participantIDs ?? []).compactMap { person(id: $0)?.name },
      transcript: meeting.transcript,
      template: choice,
      glossary: processingVocabulary(external: usesCloud),
      preferences: preferences ?? summaryPreferences,
      automaticCandidates: automaticallySelect ? automaticSummaryCandidates(for: meeting, fallback: choice) : []
    )
    input.flaggedMoments = MeetingSummaryInput.flaggedMoments(meeting.recordingMarkers, in: meeting.transcript)
    if !usesCloud || UserDefaults.standard.bool(forKey: MeetingSummaryInput.usesMemoOutsideKey) {
      input.ownMemo = String(MarkdownPlainText.make(meeting.notes).prefix(MeetingSummaryInput.memoLimit))
    }
    input.earlierTopics = earlierTopics(for: meeting, usesCloud: usesCloud)
    input.artifactScope = usesCloud ? summaryArtifactScope(ownerID: id, privacy: meeting.effectivePrivacy, llm: llm, projectID: meeting.spaceID) : nil
    let engine = configuration?.engine ?? settingsAIConfiguration.engine

    let job = pendingJob ?? PendingSummaryJob(
        id: submission?.jobID ?? UUID(),
        meetingID: id,
        choice: choice,
        engineRawValue: engine.rawValue,
        llm: llm,
        automaticallySelect: automaticallySelect,
        useCaseID: useCaseID,
        preferences: input.preferences,
        cloudDisclosureConfirmed: usesCloud && explicitSubmission,
        usesCloud: usesCloud,
        inputFingerprint: SummaryJobFingerprint.make(meeting)
      )
    guard job.meetingID == id, job.inputFingerprint != nil,
          job.engine == engine, job.llm == llm, job.usesCloud == usesCloud,
          job.inputFingerprint == SummaryJobFingerprint.make(meeting) else { return false }
    if pendingJob != nil && (job.cloudDisclosureConfirmed || job.requiresUserRetry == true || job.attemptStartedAt != nil) {
      return false
    }
    input.operationID = job.id.uuidString
    BridgeCancellationRegistry.shared.clear(operationID: job.id.uuidString)
    if pendingJob == nil {
      guard enqueueBackgroundSummary(job) else { return false }
    } else {
      guard pendingSummaryJobs.contains(where: { $0.id == job.id }) else { return false }
    }
    var startedJobs = pendingSummaryJobs
    guard let jobIndex = startedJobs.firstIndex(where: { $0.id == job.id }) else { return false }
    startedJobs[jobIndex].attemptStartedAt = startedAt
    startedJobs[jobIndex].requiresUserRetry = true
    guard persistNow(startedJobs, forKey: StorageKey.pendingSummaryJobs) else { return false }
    pendingSummaryJobs = startedJobs
    let diagnostics = SummaryDiagnostics(jobID: job.id, engine: effectiveEngine.rawValue,
      provider: usesCloud ? llm.provider.rawValue : "onDevice", model: usesCloud ? llm.modelID : "system",
      characters: meeting.transcript.reduce(0) { $0 + $1.text.count }, segments: meeting.transcript.count)
    diagnostics.record(.processingMode, code: input.preferences.processingMode.diagnosticCode)
    updateMeeting(id) { $0.status = .organizing(choice.processingLabel) }
    backgroundSummaryNotice = nil
    // Automatic OS wakeups use their delivered processing window; only a
    // person starting work in the foreground requests continued processing.
    let hasForegroundLease = summaryBackgroundScheduler.isForeground
    if hasForegroundLease {
      summaryBackgroundScheduler.begin(jobID: job.id, requestsContinuedProcessing: pendingJob == nil) { [weak self] in
        diagnostics.record(.backgroundExpiration)
        guard usesCloud else { self?.requeueOnDeviceSummary(job); return }
        self?.pauseBackgroundSummary(job, requiresUserRetry: true, reason: .backgroundSuspended)
      } onFailure: { [weak self] message in
        self?.backgroundSummaryNotice = message
      }
    }

    processing.run(id: id) { [weak self] in
      let outcome = await SummaryDiagnostics.$current.withValue(diagnostics) {
        // Wait for Keychain/files instead of turning a locked device into a
        // missing-key or provider failure.
        await ProtectedDataGate.waitUntilAvailable()
        guard !Task.isCancelled else { return Result<MeetingSummary, AIAnswerFailure>.failure(.cancelled) }
        return await MeetingSummarizer.summarize(input, engine: engine, llm: llm, authorize: { [weak self] in
          guard let self, !Task.isCancelled, self.aiWorkspaceGeneration == workspaceGeneration,
                self.currentTeamID == nil, !self.isRestoring, !self.isStoreProtected,
                self.summaryConfigurationIdentity == configurationIdentity,
                self.pendingSummaryJobs.contains(where: { $0.id == job.id }),
                let current = self.meeting(id: id), SummaryJobFingerprint.make(current) == job.inputFingerprint,
                (!usesCloud || RecordAccessPolicy.allowsSummary(current.effectivePrivacy,
                  userInitiated: explicitSubmission)) else {
            diagnostics.record(.contextChanged)
            self?.pauseBackgroundSummary(job, requiresUserRetry: true)
            return false
          }
          return true
        }, onPartial: { [weak self] text in
          guard let self, !Task.isCancelled, self.aiWorkspaceGeneration == workspaceGeneration,
                self.currentTeamID == nil, !self.isRestoring, !self.isStoreProtected,
                self.summaryConfigurationIdentity == configurationIdentity,
                self.pendingSummaryJobs.contains(where: { $0.id == job.id }),
                self.meeting(id: id)?.privacy == meeting.privacy else { return }
          self.liveSummaryPreviews[id] = SummaryStreamingPreview.visible(text)
        }, progress: { step in
          guard let self, !Task.isCancelled else { return }
          guard self.aiWorkspaceGeneration == workspaceGeneration, self.currentTeamID == nil,
                !self.isRestoring, !self.isStoreProtected,
                self.summaryConfigurationIdentity == configurationIdentity,
                let current = self.meeting(id: id), current.privacy == meeting.privacy,
                current.effectivePrivacy == meeting.effectivePrivacy,
                current.spaceID == meeting.spaceID,
                (!usesCloud || RecordAccessPolicy.allowsSummary(current.effectivePrivacy,
                  userInitiated: explicitSubmission)) else {
            self.pauseBackgroundSummary(job, requiresUserRetry: true)
            diagnostics.record(.contextChanged)
            return
          }
          self.summaryBackgroundScheduler.report(jobID: job.id, step: step)
          self.reportProcessingLease(for: id, step: step)
          self.updateMeetingTransiently(id) { meeting in
            if case .organizing = meeting.status {
              meeting.status = .organizing("\(choice.processingLabel)：\(step)")
            }
          }
        })
      }
      if Task.isCancelled { diagnostics.record(.cancelled) }
      if !ProtectedDataGate.isAvailable, !Task.isCancelled {
        // The phone was locked while the summary was being written. It is
        // finished, but notes can only be saved once the phone is unlocked:
        // keep the result, give the background time back, and save it then.
        self?.summaryBackgroundScheduler.finish(jobID: job.id, success: true)
        await ProtectedDataGate.waitUntilAvailable()
      }
      return outcome
    } apply: { [weak self] result in
      guard let self else { return }
      self.liveSummaryPreviews.removeValue(forKey: id)
      guard !Task.isCancelled,
            self.pendingSummaryJobs.contains(where: { $0.id == job.id }) else { return }
      var delivered = false
      defer {
        self.activeSummaryRuns.removeValue(forKey: job.id)
        self.summaryBackgroundScheduler.finish(jobID: job.id, success: delivered)
        self.settleProcessingLeases()
      }
      guard ProtectedDataGate.isAvailable else {
        // Keep the same request and resume automatically after unlock. Do not
        // write a failure or consume the job while protected data is unavailable.
        if let index = self.pendingSummaryJobs.firstIndex(where: { $0.id == job.id }) {
          var jobs = self.pendingSummaryJobs
          jobs[index].requiresUserRetry = false
          jobs[index].attemptStartedAt = nil
          self.pendingSummaryJobs = jobs
        }
        Task { [weak self] in
          await ProtectedDataGate.waitUntilAvailable()
          guard !Task.isCancelled else { return }
          self?.resumePendingSummariesIfNeeded()
        }
        return
      }
      self.performance.record(
        "処理（要約）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000
      )

      // A transcript/summary edit or a changed disclosure wins over the older
      // result. Hash only at the request boundaries, never on streaming ticks.
      guard let current = self.meeting(id: id) else { return }
      guard !self.isRestoring, self.isStoreWritable(), self.currentTeamID == nil,
            self.aiWorkspaceGeneration == workspaceGeneration,
            self.summaryConfigurationIdentity == configurationIdentity else {
        self.pauseBackgroundSummary(job, requiresUserRetry: true)
        return
      }
      guard SummaryJobFingerprint.make(current) == job.inputFingerprint,
            (!usesCloud || RecordAccessPolicy.allowsSummary(current.effectivePrivacy,
              userInitiated: explicitSubmission)) else {
        diagnostics.record(.contextChanged)
        self.pauseBackgroundSummary(job, requiresUserRetry: true)
        return
      }
      switch result {
      case .success(let summary):
        guard let index = self.meetings.firstIndex(where: { $0.id == id }) else { return }
        var candidateMeetings = self.meetings
        do {
          var meeting = candidateMeetings[index]
          if !meeting.summary.isEmpty, !meeting.summaryVersions.contains(where: { $0.markdown == meeting.summary }) {
            meeting.summaryVersions.append(.snapshot(record: meeting, templateID: nil,
              preferences: input.preferences, modelInfo: "手動編集・旧形式",
              knowledge: orderKnowledge(for: meeting)))
          }
          let previous = meeting.summaryVersions.first { $0.id == meeting.activeSummaryVersionID }
          let editedPoints = previous.map { $0.keyPoints != meeting.keyPoints } ?? !meeting.keyPoints.isEmpty
          let editedDecisions = previous.map { $0.decisions != meeting.decisions } ?? !meeting.decisions.isEmpty
          let editedQuestions = previous.map { $0.openQuestions != meeting.openQuestions } ?? !meeting.openQuestions.isEmpty
          let authoredFacts = previous?.knowledge?.facts.filter { $0.origin == .user } ?? []
          var knowledge = summary.knowledge
          if !authoredFacts.isEmpty {
            var merged = knowledge ?? SummaryKnowledge()
            let authoredIDs = Set(authoredFacts.map(\.id))
            merged.facts = authoredFacts + Array(merged.facts.filter { !authoredIDs.contains($0.id) }.prefix(max(0, 256 - authoredFacts.count)))
            knowledge = merged
          }
          if var existing = knowledge {
            existing.sectionOrder = input.preferences.sectionOrder
            knowledge = existing
          } else if input.preferences.sectionOrder != SummaryPreferences.defaultSectionOrder {
            knowledge = SummaryKnowledge(sectionOrder: input.preferences.sectionOrder)
          }
          meeting.summary = summary.markdown
          if !editedPoints { meeting.keyPoints = summary.keyPoints }
          if !editedDecisions { meeting.decisions = summary.decisions }
          if !editedQuestions { meeting.openQuestions = summary.openQuestions }
          meeting.status = .ready
          meeting.updatedAt = .now
          if let useCaseID { meeting.summaryUseCaseID = useCaseID.isEmpty ? nil : useCaseID }
          var version = TemplateSummary.snapshot(record: meeting, templateID: summary.templateID,
            preferences: input.preferences, modelInfo: engine == .cloud || engine == .memora ? llm.modelLabel : "端末内AI",
            evidence: summary.evidence, knowledge: knowledge,
            reconciledUserEdits: editedPoints || editedDecisions || editedQuestions || !authoredFacts.isEmpty)
          if mode != .unknown {
            version.modeBreadcrumb = SummaryModeBreadcrumb(recordID: id, mode: mode,
              templateID: summary.templateID ?? choice.id, decidedAt: version.generatedAt,
              wasCorrected: !automaticallySelect && suggestedTemplateID != choice.id)
          }
          version.presentation = summary.presentation
          meeting.summaryVersions.append(version)
          meeting.activeSummaryVersionID = version.id
          meeting.privacy = meeting.effectivePrivacy
          if input.automaticCandidates.isEmpty, case .market(let template) = input.template {
            meeting.privacy.protect(template.sensitivityClassification)
          }
          let profileIDs = [summary.templateID].compactMap { $0 } + (summary.knowledge?.selectedProfileIDs ?? [])
          for profileID in profileIDs {
            if let selected = self.summaryChoice(profileID), case .market(let template) = selected {
              meeting.privacy.protect(template.sensitivityClassification)
            }
          }
          candidateMeetings[index] = meeting
        }
        let intake = self.taskIntake(summary.actions, meetingID: id, meetingDate: current.createdAt)
        let candidateTasks = intake.tasks
        let candidateJobs = self.pendingSummaryJobs.filter { $0.id != job.id }
        diagnostics.record(.saveStarted)
        self.updateMeetingTransiently(id) { $0.status = .organizing("結果を保存しています") }
        // Deliver the result and acknowledge the job in the same transaction.
        // A failed record write must never erase its only recoverable request.
        guard self.persistBatch(meetings: candidateMeetings, { [
          (key: StorageKey.tasks, data: try RecordStore.encoded(candidateTasks)),
          (key: StorageKey.pendingSummaryJobs, data: try RecordStore.encoded(candidateJobs))
        ] }) else {
          diagnostics.record(.saveFailed)
          self.pauseBackgroundSummary(job, requiresUserRetry: true)
          return
        }
        self.meetingSearchTexts.removeValue(forKey: id)
        self.publishMeetingUpdate(candidateMeetings, at: index, previous: self.meetings[index])
        self.tasks = candidateTasks
        for taskID in intake.changedIDs {
          if let task = self.task(id: taskID) { TaskReminderScheduler.refresh(task) }
        }
        self.pendingSummaryJobs = candidateJobs
        diagnostics.record(.saveCompleted)
        diagnostics.record(.completed)
        delivered = true
        self.scheduleBackgroundSummary()
        let permitsAutomaticDelivery = self.allowsRecordAccess(id, purpose: .automaticWebhook)
        if permitsAutomaticDelivery { self.deliverSummaryToWebhooks(id) }
        self.offerPlusIfNeeded()
        self.announce(intake.mineCount > 0 ? "要約ができました。自分の宿題が\(intake.mineCount)件あります。" : "要約ができました。")
        let finishedTitle = self.meeting(id: id)?.title ?? ""
        Task { await TaskCompletionNotifier.notify(kind: "summary", meetingID: id, meetingTitle: finishedTitle, success: true) }
        // Knowledge comes after the record is readable. It never delays or
        // fails the summary.
        self.linkContinuation(of: id)
        self.knowledgeSourceChanged(meetingID: id)
        self.prepareTaskDrafts(meetingID: id)
      case .failure(.cancelled):
        diagnostics.record(.cancelled)
        // Cancelled without a newer request taking over: leave the record able
        // to be generated again rather than stuck mid-process.
        self.pauseBackgroundSummary(job, requiresUserRetry: true)
        return
      case .failure(let failure):
        diagnostics.failed(failure)
        if !usesCloud, !self.summaryBackgroundScheduler.isForeground,
           [.rateLimited, .engineNotReady, .assetsUnavailable, .server].contains(failure) {
          // iOS limits its own AI while an app is in the background.
          self.requeueOnDeviceSummary(job)
          self.backgroundSummaryNotice = "アプリを開くと、要約の続きを始めます。"
          return
        }
        if !self.summaryBackgroundScheduler.isForeground,
           [.connectionLost, .network, .timedOut, .engineNotReady, .assetsUnavailable].contains(failure) {
          self.pauseBackgroundSummary(job, requiresUserRetry: true)
          self.backgroundSummaryNotice = "アプリを閉じている間に、処理が止まりました。文字起こしと設定は残っています。もう一度お試しください。"
          return
        }
        let message = failure == .empty ? "要約が届きませんでした。もう一度お試しください。" : failure.message
        guard let index = self.meetings.firstIndex(where: { $0.id == id }) else { return }
        var candidateMeetings = self.meetings
        candidateMeetings[index].status = .failed(message)
        let candidateJobs = self.pendingSummaryJobs.filter { $0.id != job.id }
        guard self.persistBatch(meetings: candidateMeetings, { [
          (key: StorageKey.pendingSummaryJobs, data: try RecordStore.encoded(candidateJobs))
        ] }) else {
          self.pauseBackgroundSummary(job, requiresUserRetry: true)
          return
        }
        self.publishMeetingUpdate(candidateMeetings, at: index, previous: self.meetings[index])
        self.pendingSummaryJobs = candidateJobs
        self.scheduleBackgroundSummary()
        self.announce("要約を作成できませんでした。\(message)")
        let failedTitle = self.meeting(id: id)?.title ?? ""
        Task { await TaskCompletionNotifier.notify(kind: "summary", meetingID: id, meetingTitle: failedTitle, success: false) }
      }
      self.removeBackgroundSummary(meetingID: id, jobID: job.id)
    }
    activeSummaryRuns[job.id] = processing.runID(for: id)
    return true
  }

  /// Carries only the visible order for an older summary saved as history,
  /// leaving its facts to the version it came from.
  func orderKnowledge(for meeting: Meeting) -> SummaryKnowledge? {
    let order = meeting.summarySectionOrder
    guard order != SummaryPreferences.defaultSectionOrder else { return nil }
    return SummaryKnowledge(sectionOrder: order)
  }

}
