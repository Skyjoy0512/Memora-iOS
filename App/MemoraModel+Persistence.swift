import Foundation

extension MemoraModel {
  /// While the store is protected, every change that would write over data that
  /// could not be read is stopped — including deletes, restores, and the removal
  /// of files, which would otherwise leave the store and the media disagreeing.
  /// Returns false, and says why, when the change must not happen.
  func isStoreWritable() -> Bool {
    guard !isStoreProtected else {
      reportPersistenceFailure(storeProtectedMessage)
      return false
    }
    return true
  }

  /// Uncommitted capture parts are withheld from unrelated saves. The capture
  /// commit itself writes both parts with the draft removal in one transaction;
  /// until then another operation must not persist only one side (for example a
  /// summary completion saving the collection that already contains the new
  /// recording row).
  func persistableMeetings(_ meetings: [Meeting]) -> [Meeting] {
    guard let pending = uncommittedRecordingMeetingID else { return meetings }
    return meetings.filter { $0.id != pending }
  }

  func persistableLifeLogEntries(_ entries: [LifeLogEntry]) -> [LifeLogEntry] {
    guard let pending = uncommittedRecordingEntryID else { return entries }
    return entries.filter { $0.id != pending }
  }

  func encodedPersistableLifeLogEntries(_ entries: [LifeLogEntry]) throws -> Data {
    try RecordStore.encoded(persistableLifeLogEntries(entries))
  }

  func persistPendingMediaDeletions() {
    persistInBackground(pendingMediaDeletions, forKey: StorageKey.pendingMediaDeletions)
  }

  func persistAIHistory() {
    persistInBackground(aiHistory, forKey: StorageKey.aiHistory)
  }

  func persistAIMemories() {
    persistInBackground(aiMemories, forKey: StorageKey.aiMemories)
  }

  func persistTasks() {
    persistInBackground(tasks, forKey: StorageKey.tasks)
  }

  func persistLifeLog() {
    persistInBackground(lifeLogEntries, forKey: StorageKey.lifeLogEntries)
  }

  func persistMeetings() {
    let startedAt = Date()
    defer {
      performance.record(
        "保存（会議の引き渡し）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: meetings.count
      )
    }
    guard isStoreWritable() else { return }
    // Only the records that changed are encoded and written, so this no longer
    // scales with the size of the whole collection.
    let persistable = persistableMeetings(meetings)
    RecordStore.saveMeetings(persistable, onFailure: { [weak self] in
      guard let self else { return }
      self.reportPersistenceFailure(self.saveFailureMessage)
    })
  }

  /// Moves a collection that predates the row archive across, now that the first
  /// screen is up. It stays on the persistence queue; the person's first edit
  /// waits for it there instead of paying for it on the main actor.
  func stageRowArchive() {
    let startedAt = Date()
    let persistable = persistableMeetings(meetings)
    let count = persistable.count
    RecordStore.saveMeetings(persistable, onFailure: { [weak self] in
      guard let self else { return }
      self.reportPersistenceFailure(self.saveFailureMessage)
    }, onComplete: { [weak self] in
      guard let self else { return }
      self.performance.record(
        "保存（記録の移行）",
        milliseconds: Date.now.timeIntervalSince(startedAt) * 1_000,
        count: count
      )
    })
  }

  func persistSpaces() {
    persistInBackground(spaces, forKey: StorageKey.spaces)
  }

  func persistDocuments() {
    persistInBackground(documents, forKey: StorageKey.documents)
  }

  func persistInBackground<T: Encodable & Sendable>(_ value: T, forKey key: String) {
    // A store that could not be read must not be written over: the existing
    // records may still be there, and replacing them would lose them.
    guard isStoreWritable() else { return }
    if key == StorageKey.lifeLogEntries, let entries = value as? [LifeLogEntry] {
      RecordStore.save(persistableLifeLogEntries(entries), key: key) { [weak self] in
        guard let self else { return }
        self.reportPersistenceFailure(self.saveFailureMessage)
      }
      return
    }
    RecordStore.save(value, key: key) { [weak self] in
      guard let self else { return }
      self.reportPersistenceFailure(self.saveFailureMessage)
    }
  }

  /// Waits for the write and reports whether it worked, for operations that must
  /// know before doing anything else.
  @discardableResult
  func persistNow<T: Encodable>(_ value: T, forKey key: String, timingLabel: String? = nil) -> Bool {
    guard isStoreWritable() else { return false }
    do {
      if key == StorageKey.lifeLogEntries, let entries = value as? [LifeLogEntry] {
        try RecordStore.saveNow(persistableLifeLogEntries(entries), key: key, timingLabel: timingLabel)
      } else {
        try RecordStore.saveNow(value, key: key, timingLabel: timingLabel)
      }
      return true
    } catch {
      reportPersistenceFailure(saveFailureMessage)
      return false
    }
  }

  /// The records, saved before continuing. Only the changed rows are written.
  @discardableResult
  func persistMeetings(_ meetings: [Meeting]) -> Bool {
    guard isStoreWritable() else { return false }
    do {
      try RecordStore.saveMeetingsNow(persistableMeetings(meetings))
      return true
    } catch {
      reportPersistenceFailure(saveFailureMessage)
      return false
    }
  }

  /// Waits for a write of several documents that belong to one operation, and
  /// reports whether all of them landed. `removing` lets the same commit discard
  /// the draft that belongs to the operation.
  @discardableResult
  func persistBatch(
    meetings: [Meeting]? = nil,
    prepared: [UUID: Data] = [:],
    timingLabel: String? = nil,
    timestampPolicy: RecordLedgerTimestampPolicy = .changeTime,
    _ build: () throws -> [(key: String, data: Data)],
    removing: [String] = []
  ) -> Bool {
    guard isStoreWritable() else { return false }
    do {
      let persistableMeetings = meetings.map(persistableMeetings)
      if let persistableMeetings {
        try RecordStore.commitNow(writes: try build(), removing: removing, meetings: persistableMeetings,
                                  prepared: prepared, timingLabel: timingLabel,
                                  timestampPolicy: timestampPolicy)
      } else {
        try RecordStore.commitNow(writes: try build(), removing: removing, timingLabel: timingLabel,
                                  timestampPolicy: timestampPolicy)
      }
      return true
    } catch {
      reportPersistenceFailure(saveFailureMessage)
      return false
    }
  }

  /// The same commit, off the caller's turn, for a screen that must not wait on
  /// disk while it finishes.
  ///
  /// The snapshot is captured on the MainActor, and the payload is built off
  /// it. If a later MainActor save publishes a new revision while that work is
  /// running, this batch rebuilds from the latest snapshot instead of writing
  /// stale arrays over the newer state. The freshness check and writer
  /// admission happen in one MainActor turn, so a newer synchronous save
  /// cannot overtake the accepted snapshot.
  @discardableResult
  func persistBatchAsync<Payload: Sendable>(
    removing: [String] = [],
    maximumAttempts: Int = 3,
    snapshot: @escaping @MainActor () -> (
      payload: Payload, meetings: [Meeting], revision: UInt64
    ),
    build: @escaping @Sendable (Payload) async throws -> [(key: String, data: Data)]
  ) async -> Bool {
    guard isStoreWritable() else { return false }
    var captured = snapshot()
    for _ in 0..<max(1, maximumAttempts) {
      guard !Task.isCancelled else { return false }
      let payload = captured.payload
      let buildStartedAt = Date()
      let writes: [(key: String, data: Data)]
      do {
        let job = Task.detached(priority: .userInitiated) {
          try await build(payload)
        }
        writes = try await withTaskCancellationHandler {
          try await job.value
        } onCancel: {
          job.cancel()
        }
      } catch is CancellationError {
        return false
      } catch {
        if Task.isCancelled { return false }
        reportPersistenceFailure(saveFailureMessage)
        return false
      }
      #if canImport(UIKit)
      PerformanceLog.recordFromAnyThread(
        "保存（非同期ビルド評価）",
        milliseconds: Date.now.timeIntervalSince(buildStartedAt) * 1_000,
        count: writes.count
      )
      #endif
      guard !Task.isCancelled, isStoreWritable() else { return false }
      let current = snapshot()
      guard current.revision == captured.revision else {
        captured = current
        continue
      }
      let commitStartedAt = Date()
      do {
        try await RecordStore.commitAsync(writes: writes, removing: removing,
                                         meetings: captured.meetings)
      } catch is CancellationError {
        return false
      } catch {
        reportPersistenceFailure(saveFailureMessage)
        return false
      }
      #if canImport(UIKit)
      PerformanceLog.recordFromAnyThread(
        "保存（非同期コミット）",
        milliseconds: Date.now.timeIntervalSince(commitStartedAt) * 1_000,
        count: writes.count
      )
      #endif
      return true
    }
    reportPersistenceFailure(saveFailureMessage)
    return false
  }

  /// Stores one document and waits for it, without blocking the caller while the
  /// write is in flight.
  @discardableResult
  func persistNowAsync<T: Encodable>(_ value: T, forKey key: String) async -> Bool {
    guard isStoreWritable() else { return false }
    do {
      let data: Data
      if key == StorageKey.lifeLogEntries, let entries = value as? [LifeLogEntry] {
        data = try encodedPersistableLifeLogEntries(entries)
      } else {
        data = try RecordStore.encoded(value)
      }
      try await RecordStore.commitAsync(writes: [(key: key, data: data)], removing: [])
      return true
    } catch {
      reportPersistenceFailure(saveFailureMessage)
      return false
    }
  }

  func handlingPersistenceFailureLocally<Value>(_ operation: () throws -> Value) rethrows -> Value {
    try persistenceFailurePresentation.locallyHandled(operation)
  }

  func reportLedgerBackfillFailure() {
    reportPersistenceFailure(saveFailureMessage)
  }

  private func reportPersistenceFailure(_ message: String) {
    if persistenceFailurePresentation.shouldPresentGlobally { persistenceFailureMessage = message }
  }

  private var saveFailureMessage: String {
    "データを保存できませんでした。空き容量を確認してください。"
  }

  var storeProtectedMessage: String {
    "保存データを読み込めなかったため、上書きを止めています。アプリを再起動してください。"
  }

  enum StorageKey {
    static let currentTeamID = "memora.workspace.currentTeam"
    static let hasCompletedOnboarding = "hasSeenMemoraWelcome"
    static let hasOfferedPlus = "hasOfferedMemoraPlus"
    static let isSubscribed = "memoraPlusActive"
    static let planTier = "memoraPlanTier"
    static let plan = "memora.plan"
    static let account = "memoraAccount"
    static let tasks = "memoraTasks"
    static let lifeLogEntries = "memoraLifeLogEntries"
    static let meetings = "memoraMeetings"
    static let spaces = "memoraSpaces"
    static let aiEngine = "memora.aiEngine"
    static let aiProvider = "memora.aiProvider"
    static func aiModel(_ provider: LLMProvider) -> String { "memora.aiModel.\(provider.rawValue)" }
    static let people = "memoraPeople"
    static let installedTemplates = "memoraInstalledTemplates"
    static let cloudStorage = "memoraCloudStorage"
    static let activeJobs = "memoraActiveJobs"
    static let pendingSummaryJobs = "memoraPendingSummaryJobs"
    static let recordingDraft = "memoraRecordingDraft"
    static let voiceProfile = "memoraVoiceProfile"
    static let speakerProfile = "memoraSpeakerProfileReference"
    static let trash = "memoraTrash"
    static let lifeLogTrash = "memoraLifeLogTrash"
    static let aiHistory = "memoraAIHistory"
    static let activeAIConversation = "memora.activeAIConversation.v1"
    static let aiMemories = "memoraAIMemories"
    static let aiMemoryEnabled = "memora.ai.memoryEnabled"
    static let glossary = "memora.glossary"
    static let verifiedCallerNumber = "memora.calling.verifiedNumber"
    static let customTemplates = "memoraCustomTemplates"
    static let webhooks = "memora.integrations.webhooks"
    static let researchWatches = "memora.researchWatches.v1"
    static let mcpServers = "memora.integrations.mcpServers"
    static let defaultTemplate = "memora.summary.defaultTemplate"
    static let pendingMediaDeletions = "memoraPendingMediaDeletions"
    static let documents = "memoraDocuments"
    static let projectSources = "memoraProjectSources.v2"
    static let autoFilingRules = "memoraAutoFilingRules.v1"
    static let customSkills = "memora.customSkills.v1"
    static let skillUsage = "memora.skillUsage.v1"
    static let projectChats = "memoraProjectChats.v2"
    static let hasOfferedSampleDeletion = "memora.hasOfferedSampleDeletion"
    static let autoLifeLogInbox = "memoraAutoLifeLogInbox"
    static let folderDisplayMode = "memora.library.folderDisplayMode"
    static let folderSortField = "memora.library.folderSortField"
    static let folderSortAscending = "memora.library.folderSortAscending"
  }
}

extension MemoraModel {
  /// A small settings value kept as JSON in UserDefaults.
  static func storedSetting<T: Decodable>(_ type: T.Type, forKey key: String) -> T? {
    UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
  }

  static func storeSetting<T: Encodable>(_ value: T, forKey key: String) {
    UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
  }
}
