import Foundation

enum WatchRecordingEngineError: Error {
  case alreadyRecording
  case noRecording
}

enum WatchRotationOutcome {
  case rotated(WatchRecorderStart)
  case failed
}

enum WatchFinishOutcome {
  case noRecording
  case discarded
  case saved(WatchRecording)
  case saveFailed(WatchRecording)
  case unreadable(WatchRecording)
}

/// Recording and saving logic without WatchKit or UI dependencies. The
/// recorder and file-duration reader can be replaced in tests.
@MainActor
final class WatchRecordingEngine {
  let store: WatchRecordingStore
  let recorder: any WatchAudioRecording
  var durationProvider: (URL) -> TimeInterval?
  var now: () -> Date

  private(set) var activeRecordingID: UUID?
  private(set) var activePartIndex = 0
  private(set) var activePartStartedAt = Date()
  private(set) var accumulatedDuration: TimeInterval = 0
  private var pendingFailedRecordings: [UUID: WatchRecording] = [:]
  private var isEnding = false

  init(
    store: WatchRecordingStore,
    recorder: any WatchAudioRecording,
    durationProvider: @escaping (URL) -> TimeInterval? = WatchAudioFile.duration(at:),
    now: @escaping () -> Date = { Date() }
  ) {
    self.store = store
    self.recorder = recorder
    self.durationProvider = durationProvider
    self.now = now
  }

  var currentRecordingID: UUID? {
    activeRecordingID
  }

  var pendingFailedRecording: WatchRecording? {
    guard let id = activeRecordingID else { return nil }
    return pendingFailedRecordings[id]
  }

  var currentTime: TimeInterval {
    recorder.currentTime
  }

  var isRecorderRunning: Bool {
    recorder.isRecording
  }

  func isPendingFailed(recordingID: UUID) -> Bool {
    pendingFailedRecordings[recordingID] != nil
  }

  @discardableResult
  func startNewRecording(startedAt: Date? = nil) throws -> UUID {
    if let id = activeRecordingID, !recorder.isRecording, recorder.currentURL == nil {
      let pending = pendingFailedRecordings[id]
      let recording = pending ?? store.recording(id: id)
      let isUnreadableOnly = recording.map {
        !$0.parts.isEmpty && !$0.parts.contains(where: \.isReadable)
      } ?? false
      if pending?.isComplete == true || isUnreadableOnly {
        clearActiveFields()
      }
    }
    guard activeRecordingID == nil, !recorder.isRecording else {
      throw WatchRecordingEngineError.alreadyRecording
    }
    let id = UUID()
    let startDate = startedAt ?? now()
    let directory = store.directory(for: id)
    let started: WatchRecorderStart
    do {
      started = try recorder.start(recordingID: id, partIndex: 0, directory: directory)
    } catch {
      recorder.cancelPrepared()
      throw error
    }
    let recording = WatchRecording(
      id: id,
      startedAt: startDate,
      title: "Apple Watchの録音",
      parts: [],
      isComplete: false,
      savedOnWatchAt: nil,
      savedOnPhoneAt: nil
    )
    do {
      try store.add(recording)
    } catch {
      _ = recorder.stop()
      recorder.deactivateSession()
      throw error
    }
    activeRecordingID = id
    activePartIndex = started.index
    activePartStartedAt = startDate
    accumulatedDuration = 0
    return id
  }

  @discardableResult
  func resume(recordingID: UUID) throws -> WatchRecorderStart {
    guard !recorder.isRecording else { throw WatchRecordingEngineError.alreadyRecording }
    let existing: WatchRecording
    if let pending = pendingFailedRecordings[recordingID] {
      existing = pending
    } else if let stored = store.recording(id: recordingID) {
      existing = stored
    } else {
      throw WatchRecordingEngineError.noRecording
    }
    let nextIndex = (existing.parts.map(\.index).max() ?? -1) + 1
    let directory = store.directory(for: recordingID)
    let started: WatchRecorderStart
    do {
      started = try recorder.start(recordingID: recordingID, partIndex: nextIndex, directory: directory)
    } catch {
      recorder.cancelPrepared()
      throw error
    }
    activeRecordingID = recordingID
    activePartIndex = started.index
    activePartStartedAt = now()
    accumulatedDuration = existing.parts.filter(\.isReadable).reduce(0) { $0 + $1.duration }
    return started
  }

  /// Stops the current part, closes the file, reads its duration from the file
  /// itself, and records the part if the file exists. Shared by interruption,
  /// rotation, saving, battery stop, and storage stop.
  @discardableResult
  func finalizeCurrentPart(deactivate: Bool) async -> TimeInterval? {
    let hasPart = recorder.isRecording || recorder.currentURL != nil
    guard hasPart else {
      if deactivate { recorder.deactivateSession() }
      return nil
    }
    let url = recorder.stop()
    if deactivate { recorder.deactivateSession() }
    guard let url, FileManager.default.fileExists(atPath: url.path) else { return nil }
    if let measured = durationProvider(url), measured > 0 {
      appendPart(
        index: activePartIndex,
        startedAt: activePartStartedAt,
        duration: measured,
        fileName: url.lastPathComponent,
        isReadable: true
      )
      accumulatedDuration += measured
      return measured
    }
    appendPart(
      index: activePartIndex,
      startedAt: activePartStartedAt,
      duration: 0,
      fileName: url.lastPathComponent,
      isReadable: false
    )
    return nil
  }

  func rotatePart() async -> WatchRotationOutcome {
    guard let id = activeRecordingID, !isEnding else { return .failed }
    guard recorder.isRecording else {
      if recorder.currentURL != nil {
        _ = await finalizeCurrentPart(deactivate: true)
      }
      return .failed
    }
    let directory = store.directory(for: id)
    do {
      _ = try recorder.prepare(recordingID: id, partIndex: activePartIndex + 1, directory: directory)
    } catch {
      _ = await finalizeCurrentPart(deactivate: true)
      return .failed
    }
    guard activeRecordingID == id, !isEnding else {
      recorder.cancelPrepared()
      recorder.deactivateSession()
      return .failed
    }
    _ = await finalizeCurrentPart(deactivate: false)
    guard activeRecordingID == id, !isEnding else {
      recorder.cancelPrepared()
      recorder.deactivateSession()
      return .failed
    }
    do {
      let started = try recorder.startPrepared()
      activePartIndex = started.index
      activePartStartedAt = now()
      return .rotated(started)
    } catch {
      recorder.cancelPrepared()
      recorder.deactivateSession()
      return .failed
    }
  }

  func finishRecording() async -> WatchFinishOutcome {
    guard !isEnding else { return .noRecording }
    isEnding = true
    defer { isEnding = false }
    if recorder.isRecording || recorder.currentURL != nil {
      _ = await finalizeCurrentPart(deactivate: true)
    } else {
      recorder.deactivateSession()
    }
    return persistFinishedRecording(recordingID: activeRecordingID)
  }

  func retrySave() -> WatchFinishOutcome {
    if let id = activeRecordingID {
      return persistFinishedRecording(recordingID: id)
    }
    guard let pending = pendingFailedRecordings.values
      .filter({ $0.isComplete && $0.parts.contains(where: \.isReadable) })
      .sorted(by: { $0.startedAt < $1.startedAt })
      .first else {
      return .noRecording
    }
    return persistFinishedRecording(recordingID: pending.id)
  }

  /// Retries finished recordings whose final save failed while another
  /// recording was started. Interrupted recordings stay interrupted.
  func retryPendingFailedRecordings() -> [WatchRecording] {
    let ids = pendingFailedRecordings.values
      .filter { $0.isComplete && $0.parts.contains(where: \.isReadable) }
      .sorted { $0.startedAt < $1.startedAt }
      .map(\.id)
    var saved: [WatchRecording] = []
    for id in ids {
      if case .saved(let recording) = persistFinishedRecording(recordingID: id) {
        saved.append(recording)
      }
    }
    return saved
  }

  private func persistFinishedRecording(recordingID: UUID?) -> WatchFinishOutcome {
    guard let id = recordingID ?? activeRecordingID else { return .noRecording }
    guard var recording = pendingFailedRecordings[id] ?? store.recording(id: id) else {
      if activeRecordingID == id { clearActiveFields() }
      return .noRecording
    }
    if recording.parts.isEmpty {
      _ = try? store.remove(id: id)
      pendingFailedRecordings[id] = nil
      if activeRecordingID == id { clearActiveFields() }
      return .discarded
    }
    guard recording.parts.contains(where: \.isReadable) else {
      return .unreadable(recording)
    }
    recording.isComplete = true
    recording.savedOnWatchAt = now()
    pendingFailedRecordings[id] = recording
    do {
      try store.update(recording)
      pendingFailedRecordings[id] = nil
      if activeRecordingID == id { clearActiveFields() }
      return .saved(recording)
    } catch {
      return .saveFailed(recording)
    }
  }

  @discardableResult
  func interrupt() async -> TimeInterval? {
    guard !isEnding else { return nil }
    isEnding = true
    defer { isEnding = false }
    return await finalizeCurrentPart(deactivate: true)
  }

  func clearActive() {
    clearActiveFields()
  }

  func clearActiveIfStopped() {
    guard !recorder.isRecording else { return }
    clearActiveFields()
  }

  private func clearActiveFields() {
    activeRecordingID = nil
    activePartIndex = 0
    accumulatedDuration = 0
  }

  /// Selects the interrupted recording to present on start or launch. A
  /// recording with no readable part is kept on disk and in the list, but is
  /// never treated as an interrupted recording to resume.
  func interruptedRecordingForPresentation() -> WatchRecording? {
    if let pending = pendingFailedRecordings.values
      .filter({ !$0.isComplete && $0.parts.contains(where: \.isReadable) })
      .sorted(by: { $0.startedAt > $1.startedAt })
      .first {
      return pending
    }
    return store.recordings
      .filter {
        !$0.isComplete
          && $0.parts.contains(where: \.isReadable)
          && !isPendingFailed(recordingID: $0.id)
      }
      .sorted { $0.startedAt > $1.startedAt }
      .first
  }

  func recoverAfterLaunch() -> WatchRecording? {
    let incomplete = store.recordings.filter { !$0.isComplete }
    if let latest = incomplete
      .filter({ $0.parts.contains(where: \.isReadable) })
      .sorted(by: { $0.startedAt > $1.startedAt })
      .first {
      restoreInterrupted(latest)
      return latest
    }
    for empty in incomplete where empty.parts.isEmpty {
      _ = try? store.remove(id: empty.id)
    }
    return nil
  }

  func restoreInterrupted(_ recording: WatchRecording) {
    activeRecordingID = recording.id
    accumulatedDuration = recording.parts.filter(\.isReadable).reduce(0) { $0 + $1.duration }
    activePartIndex = (recording.parts.map(\.index).max() ?? -1) + 1
  }

  func markPartDelivered(recordingID: UUID, partIndex: Int, at date: Date = Date()) {
    guard var recording = pendingFailedRecordings[recordingID] ?? store.recording(id: recordingID) else { return }
    let directory = store.directory(for: recordingID)
    guard let sourceIndex = WatchTransferPlan.sourcePartIndex(
      forWireIndex: partIndex,
      in: recording,
      directory: directory
    ), let index = recording.parts.firstIndex(where: { $0.index == sourceIndex }) else { return }
    recording.parts[index].deliveredAt = date
    if pendingFailedRecordings[recordingID] != nil {
      pendingFailedRecordings[recordingID] = recording
    }
    try? store.update(recording)
  }

  private func appendPart(
    index: Int,
    startedAt: Date,
    duration: TimeInterval,
    fileName: String,
    isReadable: Bool
  ) {
    guard let id = activeRecordingID else { return }
    var recording: WatchRecording
    if let pending = pendingFailedRecordings[id] {
      recording = pending
    } else if let stored = store.recording(id: id) {
      recording = stored
    } else {
      recording = WatchRecording(
        id: id,
        startedAt: startedAt,
        title: "Apple Watchの録音",
        parts: [],
        isComplete: false,
        savedOnWatchAt: nil,
        savedOnPhoneAt: nil
      )
    }
    recording.parts.removeAll { $0.fileName == fileName }
    var partIndex = index
    if recording.parts.contains(where: { $0.index == partIndex }) {
      partIndex = (recording.parts.map(\.index).max() ?? -1) + 1
    }
    recording.parts.append(WatchRecordingPart(
      index: partIndex,
      startedAt: startedAt,
      duration: duration,
      fileName: fileName,
      isReadable: isReadable
    ))
    recording.parts.sort { $0.index < $1.index }
    do {
      try store.update(recording)
      pendingFailedRecordings[id] = nil
    } catch {
      // Keep the in-memory copy so retrySave can write it again.
      pendingFailedRecordings[id] = recording
    }
  }
}
