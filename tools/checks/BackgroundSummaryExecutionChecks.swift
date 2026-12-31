import Foundation
import SQLite3

private func makeSpeakerResult(intervals: [SpeakerInterval]) -> SpeakerAnalysisResult {
  SpeakerAnalysisResult(intervals: intervals, embeddings: [:], modelID: "fixture", modelVersion: "v1")
}

@main
enum BackgroundSummaryExecutionChecks {
  @MainActor static func main() async throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent("summary-execution-" + UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    var number = 0
    func model() throws -> MemoraModel {
      number += 1
      let value = try MemoraModel(url: root.appendingPathComponent("\(number).sqlite"))
      value.meetings = [Meeting()]
      precondition(value.persistNow(value.meetings, forKey: MemoraModel.StorageKey.meetings))
      precondition(value.persistNow(value.tasks, forKey: MemoraModel.StorageKey.tasks))
      return value
    }
    func read<T: Decodable>(_ model: MemoraModel, _ key: String, as: T.Type) throws -> T {
      guard case .data(let data) = model.store.readOutcome(key) else { preconditionFailure("missing fixture document") }
      return try JSONDecoder().decode(T.self, from: data)
    }
    func start(_ model: MemoraModel) async -> MeetingSummarizer.Request {
      precondition(model.generateSummary(model.meetings[0].id, choice: .standard, submission: intent(model)))
      for _ in 0..<1000 {
        if !MeetingSummarizer.requests.isEmpty { return MeetingSummarizer.requests.removeFirst() }
        await Task.yield()
      }
      preconditionFailure("inference not started")
    }
    func intent(_ model: MemoraModel) -> SummarySubmissionIntent {
      SummarySubmissionIntent(meetingID: model.meetings[0].id,
        inputFingerprint: SummaryJobFingerprint.make(model.meetings[0]),
        workspaceGeneration: model.aiWorkspaceGeneration,
        engine: model.settingsAIConfiguration.engine, llm: model.settingsAIConfiguration.llm)
    }
    func settle(_ model: MemoraModel) async throws {
      for _ in 0..<1000 {
        if model.processing.activeIDs.isEmpty { return }
        try await Task.sleep(for: .milliseconds(1))
      }
      preconditionFailure("processing did not settle")
    }
    let result = MeetingSummary(markdown: "# 検証結果\n公開は承認後。", actions: [
      SummaryActionItem(title: "承認を確認", owner: nil, due: nil),
      SummaryActionItem(title: "承認を確認", owner: nil, due: nil)
    ])

    // Empty segments are possible after editing; no inference/job/status write.
    let empty = try MemoraModel(url: root.appendingPathComponent("empty.sqlite"))
    empty.meetings = [Meeting()]
    empty.meetings[0].transcript[0].text = " \n\t　"
    precondition(!empty.generateSummary(empty.meetings[0].id, choice: .standard, submission: intent(empty)))
    precondition(empty.pendingSummaryJobs.isEmpty && empty.processing.activeIDs.isEmpty && MeetingSummarizer.requests.isEmpty)
    precondition(empty.meetings[0].summary == "保存済みの旧要約")

    // Actual generation -> ProcessingService -> atomic commit -> SQLite reopen.
    let success = try model()
    let request = await start(success)
    let startedJob = success.pendingSummaryJobs[0]
    let inFlight = try read(success, MemoraModel.StorageKey.pendingSummaryJobs, as: [PendingSummaryJob].self)
    precondition(inFlight[0].attemptStartedAt != nil && inFlight[0].requiresUserRetry == true,
      "Process termination could automatically resend a billed request")
    precondition(success.scheduler.starts == [startedJob.id])
    precondition(success.scheduler.continuedRequests == [true])
    request.progress("実際の出力を受信")
    precondition(success.scheduler.steps == ["実際の出力を受信"])
    request.complete.resume(returning: .success(result))
    try await settle(success)
    let reopened = LocalStore(fileURL: root.appendingPathComponent("1.sqlite"))
    try reopened.prepare()
    guard case .data(let persisted) = reopened.readOutcome(MemoraModel.StorageKey.meetings) else { fatalError() }
    let saved = try JSONDecoder().decode([Meeting].self, from: persisted)
    precondition(saved[0].summary == result.markdown && saved[0].summaryVersions.count == 2)
    let persistedVersion = saved[0].summaryVersions.last
    precondition(persistedVersion?.modeBreadcrumb?.recordID == saved[0].id
      && persistedVersion?.modeBreadcrumb?.mode == .monologue,
      "The reopened version must carry the breadcrumb written with it")
    precondition(saved[0].transcript[0].text == "承認前には公開しない。")
    let savedTasks = try read(success, MemoraModel.StorageKey.tasks, as: [MemoraTask].self)
    let savedJobs = try read(success, MemoraModel.StorageKey.pendingSummaryJobs, as: [PendingSummaryJob].self)
    precondition(savedTasks.count == 1 && savedTasks[0].assignee == nil && savedTasks[0].dueDate == nil && savedJobs.isEmpty)
    precondition(success.deliveries == 0 && success.scheduler.finishes.last?.1 == true)
    precondition(!success.meetings[0].privacy.allowsCloudAI && !success.meetings[0].privacy.allowsAutomaticAgentAccess)

    // A denied task write rolls back the summary and the queue acknowledgement.
    let failed = try model()
    let failedRequest = await start(failed)
    var db: OpaquePointer?
    precondition(sqlite3_open(root.appendingPathComponent("2.sqlite").path, &db) == SQLITE_OK)
    precondition(sqlite3_exec(db, "CREATE TRIGGER fail_summary BEFORE INSERT ON documents WHEN NEW.key='memoraTasks' BEGIN SELECT RAISE(ABORT, 'fixture failure'); END;", nil, nil, nil) == SQLITE_OK)
    failedRequest.complete.resume(returning: .success(result))
    try await settle(failed)
    let rolledBack = try read(failed, MemoraModel.StorageKey.meetings, as: [Meeting].self)
    let recoverable = try read(failed, MemoraModel.StorageKey.pendingSummaryJobs, as: [PendingSummaryJob].self)
    precondition(rolledBack[0].summary == "保存済みの旧要約" && recoverable.count == 1 && failed.tasks.isEmpty)
    precondition(failed.meetings[0].status == .waitingForSummary && recoverable[0].requiresUserRetry == true && failed.deliveries == 0)
    sqlite3_close(db)

    // OS expiry/user cancel retains the job and prevents automatic paid replay.
    let expired = try model()
    let expiredRequest = await start(expired)
    let expiredJob = expired.pendingSummaryJobs[0]
    expired.scheduler.expirations[expiredJob.id]?()
    precondition(!expired.processing.isActive(expiredJob.meetingID) && expired.pendingSummaryJobs[0].requiresUserRetry == true)
    _ = await expired.runPendingBackgroundSummaries()
    precondition(MeetingSummarizer.requests.isEmpty)
    let replacement = await start(expired)
    let replacementJob = expired.pendingSummaryJobs[0]
    expired.scheduler.expirations[expiredJob.id]?()
    expiredRequest.complete.resume(returning: .success(result))
    await Task.yield()
    precondition(expired.processing.isActive(replacementJob.meetingID) && expired.pendingSummaryJobs[0].id == replacementJob.id)
    replacement.complete.resume(returning: .success(result))
    try await settle(expired)

    // iOS stopping its own on-device AI in the background costs nothing, so the
    // same job starts again by itself when the app is opened.
    let onDevice = try model()
    onDevice.settingsAIConfiguration.engine = .foundation
    let limited = await start(onDevice)
    let limitedJob = onDevice.pendingSummaryJobs[0]
    onDevice.beginProcessingLease(for: limitedJob.meetingID)
    precondition(onDevice.processingLeases.count == 1)
    onDevice.scheduler.isForeground = false
    limited.complete.resume(returning: .failure(.rateLimited))
    try await settle(onDevice)
    precondition(onDevice.pendingSummaryJobs.count == 1 && onDevice.pendingSummaryJobs[0].requiresUserRetry != true
      && onDevice.pendingSummaryJobs[0].attemptStartedAt == nil && onDevice.meetings[0].status == .waitingForSummary)
    precondition(onDevice.processingLeases.isEmpty, "Background time was held although nothing can run in it")
    onDevice.scheduler.isForeground = true
    let resumed = Task { await onDevice.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    MeetingSummarizer.requests.removeFirst().complete.resume(returning: .success(result))
    _ = await resumed.value
    precondition(onDevice.meetings[0].status == .ready && onDevice.pendingSummaryJobs.isEmpty)

    // The old summary's deadline cannot cancel a different operation that
    // subsequently acquired the same record's ProcessingService slot.
    let ownership = try model()
    let oldRequest = await start(ownership)
    let oldJob = ownership.pendingSummaryJobs[0]
    ownership.processing.cancel(oldJob.meetingID)
    var other: CheckedContinuation<Int, Never>?
    ownership.processing.run(id: oldJob.meetingID) {
      await withCheckedContinuation { other = $0 }
    } apply: { _ in }
    while other == nil { await Task.yield() }
    ownership.pauseBackgroundSummary(oldJob, requiresUserRetry: true)
    precondition(ownership.processing.isActive(oldJob.meetingID))
    oldRequest.complete.resume(returning: .success(result))
    await Task.yield()
    precondition(ownership.processing.isActive(oldJob.meetingID))
    other?.resume(returning: 1)
    try await settle(ownership)

    // Background network interruption is not a terminal failure or silent retry.
    let network = try model()
    let networkRequest = await start(network)
    network.scheduler.isForeground = false
    networkRequest.complete.resume(returning: .failure(.connectionLost))
    try await settle(network)
    precondition(network.meetings[0].status == .waitingForSummary && network.pendingSummaryJobs.count == 1)
    precondition(network.pendingSummaryJobs[0].requiresUserRetry == true && network.backgroundSummaryNotice != nil)

    // In-flight edits/permissions/workspace ABA must never publish stale output.
    for mutate in 0..<8 {
      for checksSendBoundary in [false, true] {
        let changed = try model()
        let pending = await start(changed)
        switch mutate {
        case 0: changed.meetings[0].transcript[0].text = "訂正した原文"
        case 1: changed.meetings[0].summary = "本人の手編集"
        case 2: changed.meetings[0].privacy.revokeExternalPermissions()
        case 3: changed.aiWorkspaceGeneration = UUID()
        case 4: changed.isRestoring = true
        case 5: changed.meetings[0].spaceID = UUID()
        case 6: changed.summaryConfigurationIdentity = [UUID()]
        default: changed.meetings[0].derivedSensitivity = .sensitive
        }
        if checksSendBoundary { precondition(pending.authorize?() == false) }
        pending.complete.resume(returning: .success(result))
        try await settle(changed)
        precondition(changed.meetings[0].summary != result.markdown && changed.pendingSummaryJobs.count == 1 && changed.tasks.isEmpty)
      }
    }

    // A durable rename survives an older inference result: the new title and
    // the previous summary stay in memory and SQLite, and no tasks are added.
    let renamed = try model()
    let renamedURL = root.appendingPathComponent("\(number).sqlite")
    let renamedRequest = await start(renamed)
    let renamedTitle = "本人が付けた会議名"
    var renamedMeetings = renamed.meetings
    renamedMeetings[0].title = renamedTitle
    precondition(renamed.persistNow(renamedMeetings, forKey: MemoraModel.StorageKey.meetings))
    renamed.meetings = renamedMeetings
    renamedRequest.complete.resume(returning: .success(result))
    try await settle(renamed)
    precondition(renamed.meetings[0].title == renamedTitle && renamed.meetings[0].summary == "保存済みの旧要約")
    precondition(renamed.tasks.isEmpty && renamed.deliveries == 0)
    let renamedPersisted = try read(renamed, MemoraModel.StorageKey.meetings, as: [Meeting].self)
    precondition(renamedPersisted[0].title == renamedTitle && renamedPersisted[0].summary == "保存済みの旧要約")
    let renamedTasks = try read(renamed, MemoraModel.StorageKey.tasks, as: [MemoraTask].self)
    precondition(renamedTasks.isEmpty)
    let renamedReopened = LocalStore(fileURL: renamedURL)
    try renamedReopened.prepare()
    guard case .data(let renamedData) = renamedReopened.readOutcome(MemoraModel.StorageKey.meetings) else {
      preconditionFailure("missing renamed meeting document")
    }
    let renamedSaved = try JSONDecoder().decode([Meeting].self, from: renamedData)
    precondition(renamedSaved[0].title == renamedTitle && renamedSaved[0].summary == "保存済みの旧要約")

    // A completed deletion cannot be undone by a late summary. The fixture
    // writes the empty collection and removes the job with the production
    // queue API before the held inference returns.
    let deleted = try model()
    let deletedURL = root.appendingPathComponent("\(number).sqlite")
    let deletedRequest = await start(deleted)
    let deletedJob = deleted.pendingSummaryJobs[0]
    precondition(deleted.persistNow([Meeting](), forKey: MemoraModel.StorageKey.meetings))
    deleted.meetings = []
    deleted.removeBackgroundSummary(meetingID: deletedJob.meetingID)
    precondition(deleted.pendingSummaryJobs.isEmpty)
    deletedRequest.complete.resume(returning: .success(result))
    try await settle(deleted)
    precondition(deleted.meetings.isEmpty && deleted.tasks.isEmpty && deleted.deliveries == 0)
    precondition(deleted.pendingSummaryJobs.isEmpty && !deleted.processing.isActive(deletedJob.meetingID))
    let deletedPersisted = try read(deleted, MemoraModel.StorageKey.meetings, as: [Meeting].self)
    precondition(deletedPersisted.isEmpty)
    let deletedPersistedTasks = try read(deleted, MemoraModel.StorageKey.tasks, as: [MemoraTask].self)
    let deletedPersistedJobs = try read(deleted, MemoraModel.StorageKey.pendingSummaryJobs, as: [PendingSummaryJob].self)
    precondition(deletedPersistedTasks.isEmpty && deletedPersistedJobs.isEmpty)
    let deletedReopened = LocalStore(fileURL: deletedURL)
    try deletedReopened.prepare()
    guard case .data(let deletedData) = deletedReopened.readOutcome(MemoraModel.StorageKey.meetings) else {
      preconditionFailure("missing deleted meeting document")
    }
    let deletedSaved = try JSONDecoder().decode([Meeting].self, from: deletedData)
    guard case .data(let deletedJobData) = deletedReopened.readOutcome(MemoraModel.StorageKey.pendingSummaryJobs) else {
      preconditionFailure("missing deleted summary job document")
    }
    let deletedSavedJobs = try JSONDecoder().decode([PendingSummaryJob].self, from: deletedJobData)
    precondition(deletedSaved.isEmpty && deletedSavedJobs.isEmpty)

    // Single-flight queue uses the persisted job ID, never enqueues a duplicate.
    let queued = try model()
    let original = await start(queued)
    let attemptedJob = queued.pendingSummaryJobs[0]
    queued.pauseBackgroundSummary(attemptedJob, requiresUserRetry: false)
    original.complete.resume(returning: .failure(.cancelled))
    await Task.yield()
    _ = await queued.runPendingBackgroundSummaries()
    precondition(MeetingSummarizer.requests.isEmpty && queued.pendingSummaryJobs[0].requiresUserRetry == true)
    let queueJob = PendingSummaryJob(meetingID: queued.meetings[0].id, choice: .standard,
      engineRawValue: AIEngine.cloud.rawValue, llm: queued.settingsAIConfiguration.llm,
      automaticallySelect: false, preferences: SummaryPreferences(), cloudDisclosureConfirmed: false,
      usesCloud: true, inputFingerprint: SummaryJobFingerprint.make(queued.meetings[0]))
    precondition(queued.enqueueBackgroundSummary(queueJob))
    queued.meetings[0].privacy.classification = .general
    queued.meetings[0].privacy.allowsCloudAI = true
    queued.pendingSummaryJobs[0].inputFingerprint = SummaryJobFingerprint.make(queued.meetings[0])
    let run = Task { await queued.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    precondition(queued.pendingSummaryJobs.count == 1 && queued.pendingSummaryJobs[0].id == queueJob.id)
    precondition(queued.scheduler.continuedRequests == [true, false])
    let duplicate = await queued.runPendingBackgroundSummaries()
    precondition(!duplicate)
    MeetingSummarizer.requests.removeFirst().complete.resume(returning: .success(result))
    let queueCompleted = await run.value
    precondition(queueCompleted)

    // Legacy and changed jobs require fresh confirmation, including disclosure.
    for legacy in [true, false] {
      let stale = try model()
      let pending = await start(stale)
      let job = stale.pendingSummaryJobs[0]
      stale.pauseBackgroundSummary(job, requiresUserRetry: false)
      var unstarted = job
      unstarted.attemptStartedAt = nil
      unstarted.requiresUserRetry = nil
      precondition(stale.enqueueBackgroundSummary(unstarted))
      if legacy { stale.pendingSummaryJobs[0].inputFingerprint = nil }
      else { stale.meetings[0].transcript[0].text = "新しい内容" }
      pending.complete.resume(returning: .failure(.cancelled))
      await Task.yield()
      _ = await stale.runPendingBackgroundSummaries()
      precondition(MeetingSummarizer.requests.isEmpty && stale.pendingSummaryJobs[0].requiresUserRetry == true)
    }
    let refused = try model()
    refused.scheduler.failSubmission = true
    let fallback = await start(refused)
    precondition(refused.backgroundSummaryNotice != nil && refused.processing.isActive(refused.meetings[0].id))
    fallback.complete.resume(returning: .success(result))
    try await settle(refused)
    precondition(refused.pendingSummaryJobs.isEmpty)

    let missingKey = try model()
    let missingRequest = await start(missingKey)
    missingKey.scheduler.isForeground = false
    missingRequest.complete.resume(returning: .failure(.missingKey))
    try await settle(missingKey)
    guard case .failed = missingKey.meetings[0].status else { preconditionFailure("missing key was hidden as pending") }
    precondition(missingKey.pendingSummaryJobs.isEmpty)

    let queueFailure = try model()
    let queuedFailureJob = PendingSummaryJob(meetingID: queueFailure.meetings[0].id, choice: .standard,
      engineRawValue: AIEngine.cloud.rawValue, llm: queueFailure.settingsAIConfiguration.llm,
      automaticallySelect: false, preferences: SummaryPreferences(), cloudDisclosureConfirmed: false,
      usesCloud: true, inputFingerprint: SummaryJobFingerprint.make(queueFailure.meetings[0]))
    precondition(queueFailure.enqueueBackgroundSummary(queuedFailureJob))
    queueFailure.meetings[0].privacy.classification = .general
    queueFailure.meetings[0].privacy.allowsCloudAI = true
    queueFailure.pendingSummaryJobs[0].inputFingerprint = SummaryJobFingerprint.make(queueFailure.meetings[0])
    let failingWindow = Task { await queueFailure.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    MeetingSummarizer.requests.removeFirst().complete.resume(returning: .failure(.missingKey))
    let windowSucceeded = await failingWindow.value
    precondition(!windowSucceeded && queueFailure.pendingSummaryJobs.isEmpty)

    // A queue persistence failure must not start inference or discard input.
    let unsaved = try model()
    var unsavedDB: OpaquePointer?
    precondition(sqlite3_open(root.appendingPathComponent("\(number).sqlite").path, &unsavedDB) == SQLITE_OK)
    precondition(sqlite3_exec(unsavedDB, "CREATE TRIGGER fail_enqueue BEFORE INSERT ON documents WHEN NEW.key='memoraPendingSummaryJobs' BEGIN SELECT RAISE(ABORT, 'fixture enqueue failure'); END;", nil, nil, nil) == SQLITE_OK)
    let accepted = unsaved.generateSummary(unsaved.meetings[0].id, choice: .standard, submission: intent(unsaved))
    precondition(!accepted && unsaved.pendingSummaryJobs.isEmpty && !unsaved.processing.isActive(unsaved.meetings[0].id))
    precondition(unsaved.meetings[0].summary == "保存済みの旧要約" && MeetingSummarizer.requests.isEmpty)
    sqlite3_close(unsavedDB)

    // Typed intent is consumed once and cannot authorize another record,
    // destination, privacy revision, workspace, or restored legacy job.
    let oneShot = try model()
    let grant = intent(oneShot)
    let config = oneShot.settingsAIConfiguration
    var otherDestination = config.llm
    otherDestination.endpoint = URL(string: "https://wrong.invalid/v1")
    precondition(!oneShot.generateSummary(oneShot.meetings[0].id, choice: .standard,
      configuration: (config.engine, otherDestination), submission: grant))
    precondition(MeetingSummarizer.requests.isEmpty)
    precondition(oneShot.generateSummary(oneShot.meetings[0].id, choice: .standard, submission: grant))
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let sent = MeetingSummarizer.requests.removeFirst()
    precondition(sent.llm == config.llm && sent.llm.baseURL == config.llm.baseURL)
    precondition(sent.llm.summaryDestination.contains(config.llm.baseURL.host!))
    sent.complete.resume(returning: .failure(.missingKey))
    try await settle(oneShot)
    precondition(!oneShot.generateSummary(oneShot.meetings[0].id, choice: .standard, submission: grant))
    for classification in [RecordPrivacy.Classification.general, .personal, .sensitive] {
      let denied = try model()
      denied.meetings[0].privacy.classification = classification
      precondition(!denied.generateSummary(denied.meetings[0].id, choice: .standard, submission: intent(denied)))
    }
    let revoked = try model()
    revoked.meetings[0].privacy.revokeExternalPermissions()
    precondition(!revoked.generateSummary(revoked.meetings[0].id, choice: .standard, submission: intent(revoked)))
    let restored = try model()
    let legacy = PendingSummaryJob(meetingID: restored.meetings[0].id, choice: .standard,
      engineRawValue: config.engine.rawValue, llm: config.llm,
      automaticallySelect: false, preferences: SummaryPreferences(), cloudDisclosureConfirmed: true,
      usesCloud: true, inputFingerprint: SummaryJobFingerprint.make(restored.meetings[0]))
    precondition(restored.enqueueBackgroundSummary(legacy))
    _ = await restored.runPendingBackgroundSummaries()
    precondition(MeetingSummarizer.requests.isEmpty && restored.pendingSummaryJobs[0].requiresUserRetry == true)
    let local = try model()
    precondition(local.generateSummary(local.meetings[0].id, choice: .standard, configuration: (.foundation, config.llm)))
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let localRequest = MeetingSummarizer.requests.removeFirst()
    precondition(localRequest.engine == .foundation && !local.pendingSummaryJobs[0].usesCloud)
    localRequest.complete.resume(returning: .failure(.noEngine))
    try await settle(local)
    // An OS scheduler which never delivers a continued lease cannot block foreground inference.
    for refused in [false, true] {
      let foreground = try model()
      foreground.scheduler.failSubmission = refused
      let request = await start(foreground)
      precondition(MeetingSummarizer.requests.isEmpty)
      foreground.scheduler.isForeground = false
      request.complete.resume(returning: .success(result))
      try await settle(foreground)
      precondition(foreground.meetings[0].summary == result.markdown && foreground.pendingSummaryJobs.isEmpty)
      let records = try read(foreground, MemoraModel.StorageKey.meetings, as: [Meeting].self)
      precondition(records[0].summary == result.markdown)
    }
    // A change between tapping Generate and the first send is revalidated without an OS wait.
    for mutate in 0..<3 {
      let stale = try model()
      precondition(stale.generateSummary(stale.meetings[0].id, choice: .standard, submission: intent(stale)))
      if mutate == 0 { stale.meetings[0].privacy.revokeExternalPermissions() }
      else if mutate == 1 { stale.meetings[0].transcript[0].text = "送信前に訂正" }
      else { stale.aiWorkspaceGeneration = UUID() }
      try await settle(stale)
      precondition(MeetingSummarizer.requests.isEmpty && stale.meetings[0].summary == "保存済みの旧要約")
    }

    // Regeneration cannot undo completed/edited tasks or overwrite an authored list.
    let regenerated = try model()
    regenerated.meetings[0].keyPoints = ["生成時の要点"]
    let prior = TemplateSummary.snapshot(record: regenerated.meetings[0], templateID: nil,
      preferences: SummaryPreferences(), modelInfo: "fixture")
    regenerated.meetings[0].summaryVersions = [prior]
    regenerated.meetings[0].activeSummaryVersionID = prior.id
    regenerated.meetings[0].keyPoints = ["本人が訂正した要点"]
    let completed = MemoraTask(id: UUID(), title: "承認を確認", meetingID: regenerated.meetings[0].id,
      assignee: "本人の担当指定", dueDate: nil, isCompleted: true, detail: "本人のメモ")
    regenerated.tasks = [completed]
    let repeatRequest = await start(regenerated)
    repeatRequest.complete.resume(returning: .success(result))
    try await settle(regenerated)
    precondition(regenerated.tasks == [completed])
    precondition(regenerated.meetings[0].keyPoints == ["本人が訂正した要点"])
    precondition(regenerated.meetings[0].summaryVersions.last?.reconciledUserEdits == true)
    let savedAgain = try read(regenerated, MemoraModel.StorageKey.tasks, as: [MemoraTask].self)
    precondition(savedAgain == [completed])

    let authored = try model()
    let authoredFact = SummaryKnowledge.Fact(id: "authored", category: .keyFact, content: "本人が残した抽出情報", status: .confirmed, origin: .user)
    let authoredVersion = TemplateSummary.snapshot(record: authored.meetings[0], templateID: nil,
      preferences: SummaryPreferences(), modelInfo: "本人の編集", knowledge: .init(facts: [authoredFact]))
    authored.meetings[0].summaryVersions = [authoredVersion]
    authored.meetings[0].activeSummaryVersionID = authoredVersion.id
    let authoredRequest = await start(authored)
    var many = result
    many.knowledge = .init(facts: (0..<256).map { .init(id: "generated-\($0)", category: .keyFact,
      content: "生成情報\($0)", status: .confirmed) })
    authoredRequest.complete.resume(returning: .success(many))
    try await settle(authored)
    let retainedFacts = authored.meetings[0].summaryVersions.last!.knowledge!.facts
    precondition(retainedFacts.count == 256 && retainedFacts.first == authoredFact)
    precondition(authored.meetings[0].summaryVersions[0].knowledge?.facts == [authoredFact])

    let listRace = try model()
    let listRequest = await start(listRace)
    listRace.meetings[0].decisions = ["生成中に本人が編集した決定"]
    listRequest.complete.resume(returning: .success(result))
    try await settle(listRace)
    precondition(listRace.meetings[0].summary == "保存済みの旧要約" && listRace.tasks.isEmpty)
    precondition(listRace.meetings[0].decisions == ["生成中に本人が編集した決定"])

    // Transcript completion wording follows the actual automatic-summary state:
    // disabled, required-by-import, missing text, already queued, cloud without
    // permission and a failed queue write never promise a run that did not start.
    let defaultsKey = MemoraModel.autoSummaryAfterTranscriptionKey
    let previousAutoSummary = UserDefaults.standard.object(forKey: defaultsKey)
    defer {
      if let previousAutoSummary { UserDefaults.standard.set(previousAutoSummary, forKey: defaultsKey) }
      else { UserDefaults.standard.removeObject(forKey: defaultsKey) }
    }
    UserDefaults.standard.set(false, forKey: defaultsKey)
    let disabled = try model()
    precondition(disabled.enqueueAutomaticSummaryIfNeeded(for: disabled.meetings[0].id) == .notEnabled)
    precondition(disabled.pendingSummaryJobs.isEmpty)
    UserDefaults.standard.set(true, forKey: defaultsKey)
    let localConfiguration = disabled.settingsAIConfiguration
    disabled.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    let localAY = try model()
    localAY.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    localAY.meetings[0].transcript[0].text = "  \n\t"
    precondition(localAY.enqueueAutomaticSummaryIfNeeded(for: localAY.meetings[0].id) == .missingContent)
    precondition(localAY.pendingSummaryJobs.isEmpty)
    let queuedAutomatic = try model()
    queuedAutomatic.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    let queuedResult = queuedAutomatic.enqueueAutomaticSummaryIfNeeded(for: queuedAutomatic.meetings[0].id)
    precondition(queuedResult == .queued && queuedAutomatic.pendingSummaryJobs.count == 1)
    precondition(queuedAutomatic.pendingSummaryJobs[0].usesCloud == false)
    precondition(queuedAutomatic.enqueueAutomaticSummaryIfNeeded(for: queuedAutomatic.meetings[0].id) == .alreadyPending)
    queuedAutomatic.pendingSummaryJobs = []
    // Speaker analysis reserves the summary first; the queue leaves that job
    // untouched while analysis runs and resumes it once analysis settles.
    let reserved = try model()
    reserved.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    let reservedID = reserved.meetings[0].id
    reserved.speakerAnalysisIDs.insert(reservedID)
    precondition(reserved.enqueueAutomaticSummaryIfNeeded(for: reservedID) == .queued)
    let savedReservation = try read(reserved, MemoraModel.StorageKey.pendingSummaryJobs, as: [PendingSummaryJob].self)
    precondition(savedReservation.count == 1 && savedReservation[0].meetingID == reservedID
      && savedReservation[0].requiresUserRetry != true && savedReservation[0].attemptStartedAt == nil)
    let skipped = await reserved.runPendingBackgroundSummaries()
    precondition(!skipped && MeetingSummarizer.requests.isEmpty)
    precondition(reserved.pendingSummaryJobs.count == 1
      && reserved.pendingSummaryJobs[0].requiresUserRetry != true
      && reserved.pendingSummaryJobs[0].attemptStartedAt == nil)
    reserved.speakerAnalysisIDs.remove(reservedID)
    let resumedRun = Task { await reserved.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    MeetingSummarizer.requests.removeFirst().complete.resume(returning: .success(result))
    let resumedOK = await resumedRun.value
    precondition(resumedOK && reserved.pendingSummaryJobs.isEmpty)
    let cloudDenied = try model()
    cloudDenied.meetings[0].privacy = RecordPrivacy()
    precondition(cloudDenied.enqueueAutomaticSummaryIfNeeded(for: cloudDenied.meetings[0].id) == .cloudNotPermitted)
    precondition(cloudDenied.pendingSummaryJobs.isEmpty)
    let saveRejected = try model()
    saveRejected.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    var rejectedDB: OpaquePointer?
    precondition(sqlite3_open(root.appendingPathComponent("\(number).sqlite").path, &rejectedDB) == SQLITE_OK)
    precondition(sqlite3_exec(rejectedDB, "CREATE TRIGGER fail_auto_enqueue BEFORE INSERT ON documents WHEN NEW.key='memoraPendingSummaryJobs' BEGIN SELECT RAISE(ABORT, 'fixture auto enqueue failure'); END;", nil, nil, nil) == SQLITE_OK)
    precondition(saveRejected.enqueueAutomaticSummaryIfNeeded(for: saveRejected.meetings[0].id) == .saveFailed)
    precondition(saveRejected.pendingSummaryJobs.isEmpty)
    sqlite3_close(rejectedDB)
    let requiredImport = try model()
    requiredImport.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    UserDefaults.standard.set(false, forKey: defaultsKey)
    precondition(requiredImport.enqueueAutomaticSummaryIfNeeded(for: requiredImport.meetings[0].id, required: true) == .queued)
    precondition(requiredImport.pendingSummaryJobs.count == 1)
    requiredImport.pendingSummaryJobs = []
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.notEnabled.completionAnnouncement == "文字起こしができました。要約はまだ作成していません。")
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.queued.completionAnnouncement == "文字起こしができました。要約は自動で作成されます。")
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.cloudNotPermitted.completionAnnouncement.contains("外部AIへの送信が許可されていない"))
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.saveFailed.completionAnnouncement.contains("予約を保存できませんでした"))
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.alreadyPending.completionAnnouncement == "文字起こしができました。要約待ちです。")
    precondition(MemoraModel.AutomaticSummaryEnqueueResult.missingContent.completionAnnouncement == "文字起こしができました。")
    UserDefaults.standard.set(true, forKey: defaultsKey)
    // Review #2: a speaker-aligned transcript (and a body edit made while
    // analysis runs) refreshes only an unstarted automatic reservation, saved
    // atomically with the transcript; confirmed/started/retry jobs and metadata
    // changes stay paused.
    actor AnalysisGate {
      private var entered = false
      private var released = false
      private var continuation: CheckedContinuation<Void, Never>?
      func wait() async {
        entered = true
        guard !released else { return }
        await withCheckedContinuation { continuation in
          if released { continuation.resume() }
          else { self.continuation = continuation }
        }
      }
      func waitUntilEntered() async {
        while !entered { await Task.yield() }
      }
      func release() {
        released = true
        continuation?.resume()
        continuation = nil
      }
    }
    func prepareSpeakerMeeting(_ value: MemoraModel, cloudAllowed: Bool = false) {
      value.meetings[0].audioURL = URL(fileURLWithPath: "/fixture/audio.wav")
      value.meetings[0].transcript = [TranscriptSegment(
        id: UUID(), speaker: "検証話者", speakerIsCertain: false, timestamp: 0,
        text: "会議の内容", endTime: 10)]
      if cloudAllowed {
        value.meetings[0].privacy.classification = .general
        value.meetings[0].privacy.allowsCloudAI = true
      }
      precondition(value.persistNow(value.meetings, forKey: MemoraModel.StorageKey.meetings))
    }

    // 1. Successful alignment: the automatic summary starts once with the new
    // speaker name and ID in the model input.
    let speakerSuccess = try model()
    speakerSuccess.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    prepareSpeakerMeeting(speakerSuccess)
    let speakerSuccessID = speakerSuccess.meetings[0].id
    let enqueued = speakerSuccess.enqueueAutomaticSummaryIfNeeded(for: speakerSuccessID)
    precondition(enqueued == .queued, "enqueue failed: \(enqueued)")
    SpeakerDiarizationFixture.analyze = { _ in
      makeSpeakerResult(intervals: [SpeakerInterval(speakerID: "S1", start: 0, end: 10)])
    }
    await speakerSuccess.analyzeSpeakers(speakerSuccessID)
    precondition(speakerSuccess.meetings[0].transcript[0].speaker == "話者S1",
      "speaker=\(speakerSuccess.meetings[0].transcript[0].speaker) msg=\(speakerSuccess.speakerAnalysisMessages[speakerSuccessID] ?? "nil")")
    precondition(speakerSuccess.meetings[0].transcript[0].speakerID == "S1")
    precondition(speakerSuccess.pendingSummaryJobs[0].inputFingerprint
      == SummaryJobFingerprint.make(speakerSuccess.meetings[0]))
    let successRunTask = Task { await speakerSuccess.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let alignedRequest = MeetingSummarizer.requests.removeFirst()
    precondition(alignedRequest.input.transcript[0].speaker == "話者S1")
    precondition(alignedRequest.input.transcript[0].speakerID == "S1")
    alignedRequest.complete.resume(returning: .success(result))
    let successDone = await successRunTask.value
    precondition(successDone && speakerSuccess.pendingSummaryJobs.isEmpty)
    precondition(MeetingSummarizer.requests.isEmpty)

    // 2. Diarization failure and an empty speaker result both let the same
    // reservation start exactly once.
    let speakerFailed = try model()
    speakerFailed.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    prepareSpeakerMeeting(speakerFailed)
    let speakerFailedID = speakerFailed.meetings[0].id
    precondition(speakerFailed.enqueueAutomaticSummaryIfNeeded(for: speakerFailedID) == .queued)
    SpeakerDiarizationFixture.analyze = { _ in throw SpeakerProcessingFailure.noSpeech }
    await speakerFailed.analyzeSpeakers(speakerFailedID)
    precondition(speakerFailed.meetings[0].transcript[0].speaker == "検証話者")
    let failedRunTask = Task { await speakerFailed.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let failedSpeakerRequest = MeetingSummarizer.requests.removeFirst()
    precondition(failedSpeakerRequest.input.transcript[0].speaker == "検証話者")
    failedSpeakerRequest.complete.resume(returning: .success(result))
    let failedDone = await failedRunTask.value
    precondition(failedDone && speakerFailed.pendingSummaryJobs.isEmpty)
    precondition(MeetingSummarizer.requests.isEmpty)

    let noSpeakers = try model()
    noSpeakers.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    prepareSpeakerMeeting(noSpeakers)
    let noSpeakersID = noSpeakers.meetings[0].id
    precondition(noSpeakers.enqueueAutomaticSummaryIfNeeded(for: noSpeakersID) == .queued)
    SpeakerDiarizationFixture.analyze = { _ in makeSpeakerResult(intervals: []) }
    await noSpeakers.analyzeSpeakers(noSpeakersID)
    precondition(noSpeakers.meetings[0].transcript[0].speaker == "話者不明")
    precondition(noSpeakers.pendingSummaryJobs[0].inputFingerprint
      == SummaryJobFingerprint.make(noSpeakers.meetings[0]))
    let noSpeakersRunTask = Task { await noSpeakers.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let noSpeakersRequest = MeetingSummarizer.requests.removeFirst()
    precondition(noSpeakersRequest.input.transcript[0].speaker == "話者不明")
    noSpeakersRequest.complete.resume(returning: .success(result))
    let noSpeakersDone = await noSpeakersRunTask.value
    precondition(noSpeakersDone && noSpeakers.pendingSummaryJobs.isEmpty)
    precondition(MeetingSummarizer.requests.isEmpty)

    // 3. App termination while diarization is still running: the reservation
    // persisted before analysis continues after reopening the SQLite store.
    let terminated = try model()
    let terminatedURL = root.appendingPathComponent("\(number).sqlite")
    terminated.settingsAIConfiguration = (.foundation, localConfiguration.llm)
    prepareSpeakerMeeting(terminated)
    let terminatedID = terminated.meetings[0].id
    precondition(terminated.enqueueAutomaticSummaryIfNeeded(for: terminatedID) == .queued)
    let relaunched = try MemoraModel(url: terminatedURL)
    relaunched.meetings = try read(terminated, MemoraModel.StorageKey.meetings, as: [Meeting].self)
    relaunched.pendingSummaryJobs = try read(terminated, MemoraModel.StorageKey.pendingSummaryJobs,
      as: [PendingSummaryJob].self)
    precondition(relaunched.pendingSummaryJobs.count == 1)
    // The terminated fixture process has no live memory or delayed resume left.
    terminated.pendingSummaryJobs = []
    let relaunchedTask = Task { await relaunched.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let relaunchedRequest = MeetingSummarizer.requests.removeFirst()
    precondition(relaunchedRequest.input.transcript[0].text == "会議の内容")
    relaunchedRequest.complete.resume(returning: .success(result))
    let relaunchedDone = await relaunchedTask.value
    precondition(relaunchedDone && relaunched.pendingSummaryJobs.isEmpty)
    precondition(MeetingSummarizer.requests.isEmpty)

    // 4. Revoking external AI during analysis stops the send; editing only the
    // body during analysis follows the latest text with permission rechecked.
    let revokedDuringAnalysis = try model()
    revokedDuringAnalysis.settingsAIConfiguration = (.cloud, localConfiguration.llm)
    prepareSpeakerMeeting(revokedDuringAnalysis, cloudAllowed: true)
    let revokedID = revokedDuringAnalysis.meetings[0].id
    precondition(revokedDuringAnalysis.enqueueAutomaticSummaryIfNeeded(for: revokedID) == .queued)
    precondition(revokedDuringAnalysis.pendingSummaryJobs[0].usesCloud)
    let revokedGate = AnalysisGate()
    SpeakerDiarizationFixture.analyze = { _ in
      await revokedGate.wait()
      return makeSpeakerResult(intervals: [SpeakerInterval(speakerID: "S1", start: 0, end: 10)])
    }
    let revokedAnalysis = Task { await revokedDuringAnalysis.analyzeSpeakers(revokedID) }
    await revokedGate.waitUntilEntered()
    revokedDuringAnalysis.meetings[0].privacy.allowsCloudAI = false
    revokedDuringAnalysis.meetings[0].privacy.updatedAt = Date.now
    precondition(revokedDuringAnalysis.persistNow(revokedDuringAnalysis.meetings,
      forKey: MemoraModel.StorageKey.meetings))
    await revokedGate.release()
    await revokedAnalysis.value
    precondition(revokedDuringAnalysis.meetings[0].transcript[0].speaker == "検証話者")
    let revokedRun = await revokedDuringAnalysis.runPendingBackgroundSummaries()
    precondition(!revokedRun && MeetingSummarizer.requests.isEmpty)
    precondition(revokedDuringAnalysis.pendingSummaryJobs.count == 1
      && revokedDuringAnalysis.pendingSummaryJobs[0].requiresUserRetry == true)

    let editedDuringAnalysis = try model()
    editedDuringAnalysis.settingsAIConfiguration = (.cloud, localConfiguration.llm)
    prepareSpeakerMeeting(editedDuringAnalysis, cloudAllowed: true)
    let editedID = editedDuringAnalysis.meetings[0].id
    precondition(editedDuringAnalysis.enqueueAutomaticSummaryIfNeeded(for: editedID) == .queued)
    let editedGate = AnalysisGate()
    SpeakerDiarizationFixture.analyze = { _ in
      await editedGate.wait()
      return makeSpeakerResult(intervals: [SpeakerInterval(speakerID: "S1", start: 0, end: 10)])
    }
    let editedAnalysis = Task { await editedDuringAnalysis.analyzeSpeakers(editedID) }
    await editedGate.waitUntilEntered()
    editedDuringAnalysis.meetings[0].transcript[0].text = "解析中に直した本文"
    editedDuringAnalysis.meetings[0].updatedAt = .now
    precondition(editedDuringAnalysis.persistNow(editedDuringAnalysis.meetings,
      forKey: MemoraModel.StorageKey.meetings))
    await editedGate.release()
    await editedAnalysis.value
    precondition(editedDuringAnalysis.meetings[0].transcript[0].text == "解析中に直した本文")
    precondition(editedDuringAnalysis.meetings[0].transcript[0].speaker == "検証話者")
    precondition(editedDuringAnalysis.pendingSummaryJobs[0].inputFingerprint
      == SummaryJobFingerprint.make(editedDuringAnalysis.meetings[0]))
    let editedRunTask = Task { await editedDuringAnalysis.runPendingBackgroundSummaries() }
    while MeetingSummarizer.requests.isEmpty { await Task.yield() }
    let editedRequest = MeetingSummarizer.requests.removeFirst()
    precondition(editedRequest.input.transcript[0].text == "解析中に直した本文")
    editedRequest.complete.resume(returning: .success(result))
    let editedDone = await editedRunTask.value
    precondition(editedDone && editedDuringAnalysis.pendingSummaryJobs.isEmpty)
    precondition(MeetingSummarizer.requests.isEmpty)

    // Only the unstarted automatic reservation is refreshed. Confirmed,
    // started and retry-waiting jobs, and any non-transcript change, keep the
    // original fingerprint and stay paused.
    for kind in 0..<3 {
      let guarded = try model()
      guarded.settingsAIConfiguration = (.foundation, localConfiguration.llm)
      prepareSpeakerMeeting(guarded)
      let guardedID = guarded.meetings[0].id
      let oldMeeting = guarded.meetings[0]
      var job = PendingSummaryJob(meetingID: guardedID, choice: .standard,
        engineRawValue: AIEngine.foundation.rawValue, llm: localConfiguration.llm,
        automaticallySelect: false, preferences: SummaryPreferences(),
        cloudDisclosureConfirmed: kind == 0, usesCloud: false,
        inputFingerprint: SummaryJobFingerprint.make(oldMeeting))
      if kind == 1 { job.attemptStartedAt = .now }
      if kind == 2 { job.requiresUserRetry = true }
      precondition(guarded.enqueueBackgroundSummary(job))
      var changed = oldMeeting
      changed.transcript[0].text = "変更後の本文"
      precondition(guarded.automaticSummaryReservationRefresh(for: changed, baseline: oldMeeting) == nil)
      var movedProject = oldMeeting
      movedProject.spaceID = UUID()
      movedProject.transcript[0].text = "変更後の本文"
      precondition(guarded.automaticSummaryReservationRefresh(for: movedProject, baseline: oldMeeting) == nil)
      precondition(guarded.pendingSummaryJobs[0].inputFingerprint == SummaryJobFingerprint.make(oldMeeting))
    }
    SpeakerDiarizationFixture.analyze = { _ in throw SpeakerProcessingFailure.noSpeech }

    _ = localConfiguration

    print("BackgroundSummaryExecutionChecks: passed (production queue/generation/cancellation, automatic-summary eligibility announcements, durable rename/delete races, real SQLite atomic save and reopen; OS/model are fixtures)")
  }
}
