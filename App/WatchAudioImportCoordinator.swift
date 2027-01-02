import Foundation
#if os(iOS)
import UIKit
#endif

/// Receives Watch audio in the dedicated inbox, joins complete recordings in
/// order, hands them to the existing `importAudio`, and acknowledges the Watch
/// only after the note was saved. The queue runs one recording at a time.
@MainActor
final class WatchAudioImportCoordinator {
  enum ImportOutcome {
    case imported
    case unreadable
    case saveFailed
    case deferred
  }

  nonisolated let inbox: WatchAudioInboxStore
  let processedFileURL: URL
  private(set) var processedIDs: Set<UUID> = []
  private(set) var unreadableIDs: Set<UUID> = []
  private(set) var lastReceivedAt: Date?
  private(set) var pendingCount = 0

  var concatenate: ([URL], URL) async throws -> Void
  var durationReader: (URL) async -> TimeInterval?
  var ackSender: ((UUID) -> Void)?
  var stateChangeHandler: ((Date?, Int) -> Void)?
  weak var model: MemoraModel?

  private var processingTask: Task<Void, Never>?

  init(
    inboxDirectory: URL,
    processedFileURL: URL,
    concatenate: @escaping ([URL], URL) async throws -> Void = AudioConcatenator.concatenate,
    durationReader: @escaping (URL) async -> TimeInterval? = AudioConcatenator.duration(of:),
    ackSender: ((UUID) -> Void)? = nil
  ) {
    self.inbox = WatchAudioInboxStore(directory: inboxDirectory)
    self.processedFileURL = processedFileURL
    self.concatenate = concatenate
    self.durationReader = durationReader
    self.ackSender = ackSender
    inbox.prepare()
    loadState()
    refreshPending()
  }

  /// The single receive path shared by the production WatchConnectivity
  /// delegate and the debug simulator/device hooks. It moves the file
  /// synchronously before returning, then queues processing on the main actor.
  nonisolated func receiveWatchAudioFile(at sourceURL: URL, metadata: WatchFileMetadata) {
    do {
      try inbox.storeIncomingFile(at: sourceURL, metadata: metadata)
    } catch {
      return
    }
    Task { @MainActor [weak self] in
      self?.didStoreIncomingFile(metadata)
    }
  }

  private func didStoreIncomingFile(_ metadata: WatchFileMetadata) {
    unreadableIDs.remove(metadata.recordingID)
    lastReceivedAt = Date()
    saveState()
    refreshPending()
    scheduleProcessingIfPossible()
  }

  func refreshPending() {
    let groups = inbox.scanGroups()
    pendingCount = groups.keys.filter { !processedIDs.contains($0) }.count
    stateChangeHandler?(lastReceivedAt, pendingCount)
  }

  func pendingReason() -> WatchPendingImportReason {
    let groups = inbox.scanGroups()
    let pending = groups.filter { !processedIDs.contains($0.key) }
    guard !pending.isEmpty else { return .none }
    if pending.keys.contains(where: { unreadableIDs.contains($0) }) { return .unreadable }
    if pending.values.contains(where: { !inbox.isComplete($0) }) { return .waitingForParts }
    return .waiting
  }

  private func scheduleProcessingIfPossible() {
    guard let model, canImportNow(model) else {
      refreshPending()
      return
    }
    Task { @MainActor [weak self] in
      guard let self else { return }
      await self.processPendingImports(in: model)
    }
  }

  func processPendingImports(in model: MemoraModel) async {
    self.model = model
    refreshPending()
    if let task = processingTask {
      await task.value
      refreshPending()
      return
    }
    let task = Task { @MainActor [weak self] in
      guard let self else { return }
      await self.runQueue()
    }
    processingTask = task
    await task.value
    processingTask = nil
    refreshPending()
  }

  private func canImportNow(_ model: MemoraModel) -> Bool {
    guard !model.isImporting, !model.isRestoring, !model.isRecording, !model.isSavingCapture,
          model.currentTeamID == nil, !model.isStoreProtected, !model.isWatchImportLocked else { return false }
    #if os(iOS)
    guard UIApplication.shared.applicationState == .active else { return false }
    #endif
    return true
  }

  private func runQueue() async {
    guard let model else { return }
    var failedThisRun: Set<UUID> = []
    while !Task.isCancelled {
      refreshPending()
      guard canImportNow(model) else { return }
      let groups = inbox.scanGroups()

      // A recording that was already saved once (even if its note was deleted
      // later) is acknowledged and removed without importing it again.
      let duplicates = groups.keys.filter { processedIDs.contains($0) }
      if !duplicates.isEmpty {
        for id in duplicates {
          inbox.cleanupGroup(id)
          ackSender?(id)
        }
        refreshPending()
        continue
      }

      let candidate = groups.keys.filter { id in
        guard let parts = groups[id] else { return false }
        return !processedIDs.contains(id)
          && !failedThisRun.contains(id)
          && !unreadableIDs.contains(id)
          && inbox.isComplete(parts)
      }.sorted { lhs, rhs in
        let left = groups[lhs]?.first?.metadata.recordingStartedAt ?? .distantPast
        let right = groups[rhs]?.first?.metadata.recordingStartedAt ?? .distantPast
        return left < right
      }.first
      guard let candidate else { return }

      // If the note already exists, the previous run saved it but stopped
      // before recording the processed id; acknowledge so the Watch clears.
      if model.meeting(id: candidate) != nil {
        processedIDs.insert(candidate)
        unreadableIDs.remove(candidate)
        saveState()
        ackSender?(candidate)
        inbox.cleanupGroup(candidate)
        refreshPending()
        continue
      }

      let outcome = await importGroup(candidate, in: model)
      refreshPending()
      switch outcome {
      case .imported:
        continue
      case .unreadable:
        unreadableIDs.insert(candidate)
        saveState()
        failedThisRun.insert(candidate)
        continue
      case .saveFailed:
        failedThisRun.insert(candidate)
        continue
      case .deferred:
        return
      }
    }
  }

  private func importGroup(_ id: UUID, in model: MemoraModel) async -> ImportOutcome {
    guard let parts = inbox.scanGroups()[id], inbox.isComplete(parts) else { return .deferred }
    let sorted = parts.sorted { $0.metadata.partIndex < $1.metadata.partIndex }
    let groupDirectory = inbox.groupDirectory(id)
    let combinedURL = groupDirectory.appendingPathComponent("combined-\(id.uuidString).m4a")
    try? FileManager.default.removeItem(at: combinedURL)
    do {
      try await concatenate(sorted.map(\.audioURL), combinedURL)
    } catch let error as AudioConcatenatorError {
      try? FileManager.default.removeItem(at: combinedURL)
      switch error {
      case .unreadablePart, .noAudioTrack:
        return .unreadable
      case .noParts, .cannotCreateExportSession:
        return .saveFailed
      }
    } catch {
      // Disk pressure or an interrupted export is retried on the next pass;
      // it does not mean the Watch audio is unreadable.
      try? FileManager.default.removeItem(at: combinedURL)
      return .saveFailed
    }
    guard canImportNow(model) else {
      try? FileManager.default.removeItem(at: combinedURL)
      return .deferred
    }
    let expected = sorted.reduce(0) { $0 + $1.metadata.duration }
    guard let actual = await durationReader(combinedURL), actual > 0 else {
      try? FileManager.default.removeItem(at: combinedURL)
      return .unreadable
    }
    if expected > 0 {
      let tolerance = max(1.0, expected * 0.05)
      guard actual + tolerance >= expected else {
        try? FileManager.default.removeItem(at: combinedURL)
        return .unreadable
      }
    }
    guard canImportNow(model) else {
      try? FileManager.default.removeItem(at: combinedURL)
      return .deferred
    }
    let first = sorted[0].metadata
    let savedID = await model.importAudio(
      from: combinedURL,
      spaceID: nil,
      importContext: nil,
      recordingID: id,
      recordingStartedAt: first.recordingStartedAt,
      title: "Apple Watchの録音",
      source: .appleWatch,
      openRecord: false,
      reportsErrors: false
    )
    try? FileManager.default.removeItem(at: combinedURL)
    guard savedID != nil else { return .saveFailed }
    processedIDs.insert(id)
    unreadableIDs.remove(id)
    saveState()
    ackSender?(id)
    inbox.cleanupGroup(id)
    refreshPending()
    return .imported
  }

  private func loadState() {
    guard let data = try? Data(contentsOf: processedFileURL),
          let state = try? JSONDecoder().decode(WatchAudioImportState.self, from: data)
    else { return }
    processedIDs = Set(state.processedRecordingIDs.compactMap(UUID.init(uuidString:)))
    unreadableIDs = Set((state.unreadableRecordingIDs ?? []).compactMap(UUID.init(uuidString:)))
    lastReceivedAt = state.lastReceivedAt
  }

  private func saveState() {
    let state = WatchAudioImportState(
      processedRecordingIDs: processedIDs.map(\.uuidString).sorted(),
      lastReceivedAt: lastReceivedAt,
      unreadableRecordingIDs: unreadableIDs.map(\.uuidString).sorted()
    )
    do {
      try FileManager.default.createDirectory(
        at: processedFileURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
      )
      let data = try JSONEncoder().encode(state)
      try data.write(to: processedFileURL, options: [.atomic])
    } catch {
      // The saved note is still the source of truth; dedup keeps trying on the
      // next launch with the ids that did persist.
    }
  }
}
