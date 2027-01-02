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
  private(set) var pendingFailedRecording: WatchRecording?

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

  var currentTime: TimeInterval {
    recorder.currentTime
  }

  var isRecorderRunning: Bool {
    recorder.isRecording
  }

  @discardableResult
  func startNewRecording(startedAt: Date? = nil) throws -> UUID {
    guard activeRecordingID == nil, !recorder.isRecording else {
      throw WatchRecordingEngineError.alreadyRecording
    }
    let id = UUID()
    let startDate = startedAt ?? now()
    let directory = store.directory(for: id)
    let started = try recorder.start(recordingID: id, partIndex: 0, directory: directory)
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
    pendingFailedRecording = nil
    return id
  }

  @discardableResult
  func resume(recordingID: UUID) throws -> WatchRecorderStart {
    guard !recorder.isRecording else { throw WatchRecordingEngineError.alreadyRecording }
    guard let existing = pendingFailedRecording ?? store.recording(id: recordingID) else {
      throw WatchRecordingEngineError.noRecording
    }
    let nextIndex = (existing.parts.map(\.index).max() ?? -1) + 1
    let directory = store.directory(for: recordingID)
    let started = try recorder.start(recordingID: recordingID, partIndex: nextIndex, directory: directory)
    activeRecordingID = recordingID
    activePartIndex = started.index
    activePartStartedAt = now()
    accumulatedDuration = existing.totalDuration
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
    guard let url else { return nil }
    let exists = FileManager.default.fileExists(atPath: url.path)
    let measured = durationProvider(url) ?? 0
    if exists {
      appendPart(index: activePartIndex, startedAt: activePartStartedAt, duration: measured, fileName: url.lastPathComponent)
      accumulatedDuration += max(0, measured)
      return measured
    }
    return nil
  }

  func rotatePart() async -> WatchRotationOutcome {
    guard let id = activeRecordingID else { return .failed }
    let directory = store.directory(for: id)
    do {
      _ = try recorder.prepare(recordingID: id, partIndex: activePartIndex + 1, directory: directory)
    } catch {
      _ = await finalizeCurrentPart(deactivate: true)
      return .failed
    }
    _ = await finalizeCurrentPart(deactivate: false)
    do {
      let started = try recorder.startPrepared()
      activePartIndex = started.index
      activePartStartedAt = now()
      return .rotated(started)
    } catch {
      recorder.deactivateSession()
      return .failed
    }
  }

  func finishRecording() async -> WatchFinishOutcome {
    if recorder.isRecording || recorder.currentURL != nil {
      _ = await finalizeCurrentPart(deactivate: true)
    } else {
      recorder.deactivateSession()
    }
    return persistFinishedRecording()
  }

  func retrySave() -> WatchFinishOutcome {
    persistFinishedRecording()
  }

  private func persistFinishedRecording() -> WatchFinishOutcome {
    guard let id = activeRecordingID else { return .noRecording }
    guard var recording = pendingFailedRecording ?? store.recording(id: id) else {
      activeRecordingID = nil
      return .noRecording
    }
    if recording.parts.isEmpty {
      _ = try? store.remove(id: id)
      activeRecordingID = nil
      pendingFailedRecording = nil
      accumulatedDuration = 0
      return .discarded
    }
    recording.isComplete = true
    recording.savedOnWatchAt = now()
    pendingFailedRecording = recording
    do {
      try store.update(recording)
      pendingFailedRecording = nil
      return .saved(recording)
    } catch {
      return .saveFailed(recording)
    }
  }

  @discardableResult
  func interrupt() async -> TimeInterval? {
    await finalizeCurrentPart(deactivate: true)
  }

  func clearActive() {
    activeRecordingID = nil
    activePartIndex = 0
    accumulatedDuration = 0
    pendingFailedRecording = nil
  }

  func recoverAfterLaunch() -> WatchRecording? {
    let incomplete = store.recordings.filter { !$0.isComplete }
    if let latest = incomplete.first(where: { !$0.parts.isEmpty }) {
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
    accumulatedDuration = recording.totalDuration
    activePartIndex = (recording.parts.map(\.index).max() ?? -1) + 1
  }

  func markPartDelivered(recordingID: UUID, partIndex: Int, at date: Date = Date()) {
    guard var recording = pendingFailedRecording ?? store.recording(id: recordingID),
          let index = recording.parts.firstIndex(where: { $0.index == partIndex })
    else { return }
    recording.parts[index].deliveredAt = date
    if pendingFailedRecording?.id == recordingID {
      pendingFailedRecording = recording
    }
    try? store.update(recording)
  }

  private func appendPart(index: Int, startedAt: Date, duration: TimeInterval, fileName: String) {
    guard let id = activeRecordingID else { return }
    var recording = pendingFailedRecording ?? store.recording(id: id) ?? WatchRecording(
      id: id,
      startedAt: startedAt,
      title: "Apple Watchの録音",
      parts: [],
      isComplete: false,
      savedOnWatchAt: nil,
      savedOnPhoneAt: nil
    )
    recording.parts.removeAll { $0.fileName == fileName }
    var partIndex = index
    if recording.parts.contains(where: { $0.index == partIndex }) {
      partIndex = (recording.parts.map(\.index).max() ?? -1) + 1
    }
    recording.parts.append(WatchRecordingPart(
      index: partIndex,
      startedAt: startedAt,
      duration: duration,
      fileName: fileName
    ))
    recording.parts.sort { $0.index < $1.index }
    pendingFailedRecording = recording
    do {
      try store.update(recording)
    } catch {
      // Keep the in-memory copy so retrySave can write it again.
    }
  }
}
