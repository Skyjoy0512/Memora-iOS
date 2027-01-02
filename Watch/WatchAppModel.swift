import AVFAudio
import Foundation
import Observation
import WatchKit

enum WatchScreen: Equatable {
  case main
  case recording
  case confirm
  case saving
  case saved
  case list
  case interrupted
  case micUnavailable
  case lowBattery(Int)
  case batteryStopped(TimeInterval)
  case storageLowBefore
  case storageStopped(TimeInterval)
  case longRecording
  case saveFailed
}

enum WatchTransferStatus {
  case sending
  case waiting
  case saved
}

@MainActor
@Observable
final class WatchAppModel {
  // MARK: - Published state

  var screen: WatchScreen = .main
  var recordings: [WatchRecording] = []
  var elapsed: TimeInterval = 0
  var voiceLevel: Double = 0
  var isRecording = false
  var isReachable = false
  var reduceMotion = false
  var isWristDown = false
  var savingStart = Date()
  #if DEBUG
  var debugBatteryPercentOverride: Int?
  var debugElapsedOverride: TimeInterval?
  var isDebugPanelPresented = false
  #endif

  // MARK: - Dependencies

  @ObservationIgnored let store = WatchRecordingStore()
  @ObservationIgnored private let recorder = WatchRecorder()
  @ObservationIgnored let connectivity = WatchTransferManager()
  @ObservationIgnored private let notifications = WatchNotificationScheduler.shared

  // MARK: - Recording state

  @ObservationIgnored private var activeRecordingID: UUID?
  @ObservationIgnored private var activePartIndex = 0
  @ObservationIgnored private var activePartStartedAt = Date()
  @ObservationIgnored private var accumulatedDuration: TimeInterval = 0
  @ObservationIgnored private var nextReminderAt: TimeInterval = 7_200
  @ObservationIgnored private var reminderStage = 0
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
  @ObservationIgnored private var pendingQuickEntry = false
  @ObservationIgnored private var hasAppeared = false
  @ObservationIgnored private var pendingFailedRecording: WatchRecording?

  // MARK: - Lifecycle

  init() {
    WKInterfaceDevice.current().isBatteryMonitoringEnabled = true
    notifications.configure()
    notifications.shouldPresentInForeground = { [weak self] in
      self?.isWristDown ?? false
    }
    connectivity.ackHandler = { [weak self] id in
      self?.receiveSavedAcknowledgement(recordingID: id)
    }
    connectivity.reachabilityHandler = { [weak self] reachable in
      self?.isReachable = reachable
    }
    observeInterruptions()
    recoverAfterLaunch()
  }

  deinit {
    if let interruptionObserver {
      NotificationCenter.default.removeObserver(interruptionObserver)
    }
  }

  func onAppear() {
    hasAppeared = true
    if pendingQuickEntry {
      pendingQuickEntry = false
      startQuickEntry()
    }
  }

  func handleURL(_ url: URL) {
    guard url.scheme == WatchQuickEntry.urlScheme, url.host == WatchQuickEntry.recordHost else { return }
    if hasAppeared {
      startQuickEntry()
    } else {
      pendingQuickEntry = true
    }
  }

  // MARK: - Queries

  var unsentCount: Int {
    recordings.filter { $0.savedOnPhoneAt == nil && !$0.parts.isEmpty }.count
  }

  func status(for recording: WatchRecording) -> WatchTransferStatus {
    if recording.savedOnPhoneAt != nil { return .saved }
    if isReachable { return .sending }
    return .waiting
  }

  var currentDuration: TimeInterval {
    elapsed
  }

  // MARK: - Starting

  private func startQuickEntry() {
    if isRecording {
      screen = .recording
      return
    }
    if let incomplete = recordings.first(where: { !$0.isComplete && !$0.parts.isEmpty }) {
      restoreInterrupted(incomplete)
      return
    }
    Task { await requestStart(quick: true, ignoringLowBattery: false) }
  }

  func requestStartFromMain() {
    Task { await requestStart(quick: false, ignoringLowBattery: false) }
  }

  func startAfterLowBatteryApproval() {
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  private func requestStart(quick: Bool, ignoringLowBattery: Bool) async {
    guard !isRecording, screen != .saving else { return }
    if let incomplete = recordings.first(where: { !$0.isComplete && !$0.parts.isEmpty }) {
      restoreInterrupted(incomplete)
      return
    }
    if !ignoringLowBattery, let percent = batteryPercent(), percent <= 20, !isCharging {
      screen = .lowBattery(percent)
      return
    }
    guard hasEnoughStorageToStart() else {
      screen = .storageLowBefore
      return
    }
    let granted = await microphoneGranted()
    guard granted else {
      screen = .micUnavailable
      return
    }
    await notifications.ensureAuthorization()
    beginNewRecording()
  }

  private func beginNewRecording() {
    let id = UUID()
    let startedAt = Date()
    let directory = store.directory(for: id)
    do {
      WKInterfaceDevice.current().play(.start)
      _ = try recorder.start(recordingID: id, partIndex: 0, directory: directory)
      let recording = WatchRecording(
        id: id,
        startedAt: startedAt,
        title: "Apple Watchの録音",
        parts: [],
        isComplete: false,
        savedOnWatchAt: nil,
        savedOnPhoneAt: nil
      )
      try store.add(recording)
      syncRecordings()
      activeRecordingID = id
      #if DEBUG
      debugLog("WATCH_DEBUG started id=\(id.uuidString)")
      #endif
      activePartIndex = 0
      activePartStartedAt = startedAt
      accumulatedDuration = 0
      elapsed = 0
      voiceLevel = 0
      nextReminderAt = 7_200
      reminderStage = 0
      pendingFailedRecording = nil
      isRecording = true
      screen = .recording
      startTimer()
      notifications.scheduleTwoHourReminder(after: nextReminderAt)
    } catch {
      recorder.stop()
      try? store.remove(id: id)
      syncRecordings()
      screen = .micUnavailable
    }
  }

  private func microphoneGranted() async -> Bool {
    switch AVAudioApplication.shared.recordPermission {
    case .granted:
      return true
    case .denied:
      return false
    case .undetermined:
      return await withCheckedContinuation { continuation in
        AVAudioApplication.requestRecordPermission { granted in
          continuation.resume(returning: granted)
        }
      }
    @unknown default:
      return false
    }
  }

  // MARK: - Timer and live updates

  private func startTimer() {
    timer?.invalidate()
    let newTimer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
      Task { @MainActor in
        self?.tick()
      }
    }
    RunLoop.main.add(newTimer, forMode: .common)
    timer = newTimer
  }

  private func stopTimer() {
    timer?.invalidate()
    timer = nil
  }

  private func tick() {
    guard isRecording, recorder.isRecording else { return }
    let partTime = recorder.currentTime
    #if DEBUG
    elapsed = debugElapsedOverride ?? (accumulatedDuration + partTime)
    #else
    elapsed = accumulatedDuration + partTime
    #endif
    let raw = recorder.updateMeter()
    voiceLevel = voiceLevel * 0.72 + raw * 0.28

    if partTime >= 900 {
      rotatePart()
      return
    }
    if elapsed >= nextReminderAt, screen != .longRecording {
      presentLongReminder()
    }
    checkBatteryDuringRecording()
    if Int(elapsed * 10) % 50 == 0 {
      checkStorageDuringRecording()
    }
  }

  // MARK: - Parts and rotation

  private func rotatePart() {
    guard isRecording, let id = activeRecordingID else { return }
    let duration = recorder.stop()
    isRecording = false
    if duration > 0.05 {
      appendPart(index: activePartIndex, startedAt: activePartStartedAt, duration: duration)
    }
    accumulatedDuration += max(0, duration)
    activePartIndex += 1
    activePartStartedAt = Date()
    do {
      _ = try recorder.start(recordingID: id, partIndex: activePartIndex, directory: store.directory(for: id))
      isRecording = true
    } catch {
      finishAfterUnexpectedStop(showBattery: false)
    }
  }

  private func appendPart(index: Int, startedAt: Date, duration: TimeInterval) {
    guard let id = activeRecordingID, var recording = store.recording(id: id) ?? pendingFailedRecording else { return }
    let part = WatchRecordingPart(
      index: index,
      startedAt: startedAt,
      duration: duration,
      fileName: String(format: "part-%03d.m4a", index)
    )
    recording.parts.removeAll { $0.index == index }
    recording.parts.append(part)
    recording.parts.sort { $0.index < $1.index }
    pendingFailedRecording = recording
    do {
      try store.update(recording)
      syncRecordings()
    } catch {
      // Keep the in-memory copy so "もう一度保存する" can retry writing it.
    }
  }

  // MARK: - Ending

  func showConfirm() {
    guard isRecording else { return }
    screen = .confirm
  }

  func continueRecording() {
    guard isRecording else { return }
    screen = .recording
  }

  func finishRecording() {
    guard screen != .saving else { return }
    if isRecording {
      stopTimer()
      let duration = recorder.stop()
      isRecording = false
      if duration > 0.05 {
        appendPart(index: activePartIndex, startedAt: activePartStartedAt, duration: duration)
      }
      accumulatedDuration += max(0, duration)
      elapsed = accumulatedDuration
    }
    notifications.cancelTwoHourReminder()

    guard let id = activeRecordingID else {
      screen = .main
      return
    }
    guard var recording = pendingFailedRecording ?? store.recording(id: id) else {
      screen = .main
      return
    }
    if recording.parts.isEmpty {
      try? store.remove(id: id)
      activeRecordingID = nil
      pendingFailedRecording = nil
      syncRecordings()
      screen = .main
      return
    }
    recording.isComplete = true
    recording.savedOnWatchAt = Date()
    pendingFailedRecording = recording
    do {
      try store.update(recording)
      pendingFailedRecording = nil
      syncRecordings()
    } catch {
      screen = .saveFailed
      return
    }
    enqueueTransfer(recording)
    beginSavingAnimation()
  }

  func retrySave() {
    guard let recording = pendingFailedRecording else {
      finishRecording()
      return
    }
    var completed = recording
    completed.isComplete = true
    completed.savedOnWatchAt = Date()
    do {
      try store.update(completed)
      pendingFailedRecording = nil
      syncRecordings()
    } catch {
      screen = .saveFailed
      return
    }
    enqueueTransfer(completed)
    beginSavingAnimation()
  }

  private func beginSavingAnimation() {
    savingStart = Date()
    screen = .saving
    let delay = reduceMotion ? 0.35 : 2.15
    Task { [weak self] in
      try? await Task.sleep(for: .seconds(delay))
      await MainActor.run {
        guard let self, self.screen == .saving else { return }
        WKInterfaceDevice.current().play(.success)
        self.screen = .saved
      }
    }
  }

  func closeSaved() {
    activeRecordingID = nil
    pendingFailedRecording = nil
    screen = .main
    syncRecordings()
  }

  func closeSaveFailure() {
    screen = .main
  }

  func openList() {
    screen = .list
  }

  func backToMain() {
    screen = .main
  }

  // MARK: - Interruptions and resuming

  private func observeInterruptions() {
    interruptionObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.interruptionNotification,
      object: nil,
      queue: .main
    ) { [weak self] notification in
      guard let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
            let type = AVAudioSession.InterruptionType(rawValue: raw)
      else { return }
      if type == .began {
        Task { @MainActor in
          self?.handleInterruptionBegan()
        }
      }
    }
  }

  private func handleInterruptionBegan() {
    guard isRecording, let id = activeRecordingID else { return }
    #if DEBUG
    debugLog("WATCH_DEBUG interrupted id=\(id.uuidString) elapsed=\(WatchFormat.elapsed(elapsed))")
    #endif
    stopTimer()
    let duration = recorder.stop()
    isRecording = false
    if duration > 0.05 {
      appendPart(index: activePartIndex, startedAt: activePartStartedAt, duration: duration)
    }
    accumulatedDuration += max(0, duration)
    elapsed = accumulatedDuration
    notifications.cancelTwoHourReminder()
    if let recording = store.recording(id: id), recording.parts.isEmpty {
      // Nothing was finalized yet; keep the screen so the person can decide.
      screen = .interrupted
    } else {
      screen = .interrupted
    }
    notifications.notifyInterruption()
  }

  func resumeRecording() {
    guard !isRecording, let id = activeRecordingID else { return }
    guard hasEnoughStorageToStart() else {
      screen = .storageLowBefore
      return
    }
    let existing = pendingFailedRecording ?? store.recording(id: id)
    let nextIndex = (existing?.parts.map(\.index).max() ?? -1) + 1
    accumulatedDuration = existing?.totalDuration ?? accumulatedDuration
    do {
      WKInterfaceDevice.current().play(.start)
      _ = try recorder.start(recordingID: id, partIndex: nextIndex, directory: store.directory(for: id))
      activePartIndex = nextIndex
      activePartStartedAt = Date()
      isRecording = true
      #if DEBUG
      debugLog("WATCH_DEBUG resumed id=\(id.uuidString) part=\(nextIndex)")
      #endif
      if nextReminderAt <= accumulatedDuration {
        nextReminderAt = accumulatedDuration >= 7_200
          ? (floor(accumulatedDuration / 3_600) + 1) * 3_600
          : 7_200
      }
      screen = .recording
      startTimer()
      notifications.scheduleTwoHourReminder(after: max(0, nextReminderAt - accumulatedDuration))
    } catch {
      screen = .micUnavailable
    }
  }

  // MARK: - Battery, storage and long-recording reminders

  private func batteryPercent() -> Int? {
    #if DEBUG
    if let override = debugBatteryPercentOverride { return override }
    #endif
    let device = WKInterfaceDevice.current()
    let level = device.batteryLevel
    guard level >= 0 else { return nil }
    return Int((level * 100).rounded())
  }

  private var isCharging: Bool {
    #if DEBUG
    if debugBatteryPercentOverride != nil { return false }
    #endif
    let state = WKInterfaceDevice.current().batteryState
    return state == .charging || state == .full
  }

  private func checkBatteryDuringRecording() {
    guard isRecording else { return }
    #if DEBUG
    if let override = debugBatteryPercentOverride {
      if override <= 5 { finishAfterUnexpectedStop(showBattery: true) }
      return
    }
    #endif
    let device = WKInterfaceDevice.current()
    let level = device.batteryLevel
    let state = device.batteryState
    guard level >= 0, level <= 0.05, state != .charging, state != .full else { return }
    finishAfterUnexpectedStop(showBattery: true)
  }

  private func finishAfterUnexpectedStop(showBattery: Bool) {
    guard let id = activeRecordingID else { return }
    if isRecording {
      stopTimer()
      let duration = recorder.stop()
      isRecording = false
      if duration > 0.05 {
        appendPart(index: activePartIndex, startedAt: activePartStartedAt, duration: duration)
      }
      accumulatedDuration += max(0, duration)
      elapsed = accumulatedDuration
    }
    notifications.cancelTwoHourReminder()
    guard var recording = pendingFailedRecording ?? store.recording(id: id), !recording.parts.isEmpty else {
      screen = .main
      return
    }
    recording.isComplete = true
    recording.savedOnWatchAt = Date()
    pendingFailedRecording = recording
    do {
      try store.update(recording)
      pendingFailedRecording = nil
      syncRecordings()
    } catch {
      screen = .saveFailed
      return
    }
    enqueueTransfer(recording)
    WKInterfaceDevice.current().play(.success)
    if showBattery {
      notifications.notifyBatteryStopped()
      screen = .batteryStopped(recording.totalDuration)
    } else {
      screen = .storageStopped(recording.totalDuration)
    }
  }

  private func checkStorageDuringRecording() {
    guard isRecording else { return }
    if availableStorageBytes() < 5 * 1_024 * 1_024 {
      finishAfterUnexpectedStop(showBattery: false)
    }
  }

  private func hasEnoughStorageToStart() -> Bool {
    availableStorageBytes() > 50 * 1_024 * 1_024
  }

  private func availableStorageBytes() -> Int64 {
    let url = URL(fileURLWithPath: NSHomeDirectory())
    if let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityKey]),
       let capacity = values.volumeAvailableCapacity {
      return Int64(capacity)
    }
    return Int64.max
  }

  private func presentLongReminder() {
    guard isRecording else { return }
    let stage = reminderStage
    reminderStage += 1
    nextReminderAt += 3_600
    if stage == 0 {
      WKInterfaceDevice.current().play(.notification)
    }
    screen = .longRecording
  }

  func continueFromLongReminder() {
    guard isRecording else { return }
    screen = .recording
  }

  func closeBatteryStopped() {
    activeRecordingID = nil
    pendingFailedRecording = nil
    screen = .main
    syncRecordings()
  }

  func closeStorageStopped() {
    activeRecordingID = nil
    pendingFailedRecording = nil
    screen = .main
    syncRecordings()
  }

  func closeStorageLow() {
    screen = .main
  }

  func closeMicUnavailable() {
    screen = .main
  }

  func cancelLowBatteryStart() {
    screen = .main
  }

  // MARK: - Transfer and recovery

  private func enqueueTransfer(_ recording: WatchRecording) {
    let directory = store.directory(for: recording.id)
    connectivity.enqueue(recording: recording, directory: directory)
  }

  /// Single handling path for the iPhone's "saved" acknowledgement. The
  /// production WatchConnectivity delegate and DEBUG hooks both call this.
  func receiveSavedAcknowledgement(recordingID id: UUID) {
    guard var recording = store.recording(id: id) else { return }
    if recording.savedOnPhoneAt == nil {
      #if DEBUG
      debugLog("WATCH_DEBUG ack before id=\(id.uuidString) files=\(audioFilesExist(for: recording))")
      #endif
      recording.savedOnPhoneAt = Date()
      try? store.update(recording)
      store.deleteAudio(for: id)
      syncRecordings()
      #if DEBUG
      debugLog("WATCH_DEBUG ack after id=\(id.uuidString) files=\(audioFilesExist(for: recording))")
      #endif
    }
  }

  private func audioFilesExist(for recording: WatchRecording) -> Bool {
    recording.parts.contains { part in
      FileManager.default.fileExists(atPath: store.audioURL(recordingID: recording.id, fileName: part.fileName).path)
    }
  }

  #if DEBUG
  private func debugLog(_ message: String) {
    print(message)
    if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
      let logURL = documents.appendingPathComponent("WatchDebug.log")
      let previous = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
      try? (previous + message + "\n").write(to: logURL, atomically: true, encoding: .utf8)
    }
  }

  func debugResetOverrides() {
    debugBatteryPercentOverride = nil
    debugElapsedOverride = nil
    isDebugPanelPresented = false
  }

  func debugStartLowBatteryPrompt(percent: Int) {
    debugBatteryPercentOverride = percent
    debugElapsedOverride = nil
    isDebugPanelPresented = false
  }

  func debugStartBatteryStopTest() {
    debugBatteryPercentOverride = 5
    debugElapsedOverride = 10
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugStartLongRecordingTest() {
    debugBatteryPercentOverride = nil
    debugElapsedOverride = 7_200
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugStartInterruptionTest() {
    debugBatteryPercentOverride = nil
    debugElapsedOverride = nil
    isDebugPanelPresented = false
    Task {
      await requestStart(quick: false, ignoringLowBattery: true)
      try? await Task.sleep(for: .milliseconds(800))
      self.handleInterruptionBegan()
    }
  }

  func debugSendSavedAcknowledgementForLatestUnsent() {
    isDebugPanelPresented = false
    guard let recording = recordings.first(where: { $0.isComplete && $0.savedOnPhoneAt == nil }) else {
      debugLog("WATCH_DEBUG ack no-unsent")
      return
    }
    receiveSavedAcknowledgement(recordingID: recording.id)
  }
  #endif

  private func recoverAfterLaunch() {
    syncRecordings()
    let incomplete = recordings.filter { !$0.isComplete }
    if let latest = incomplete.first(where: { !$0.parts.isEmpty }) {
      restoreInterrupted(latest)
    } else {
      for empty in incomplete where empty.parts.isEmpty {
        try? store.remove(id: empty.id)
      }
      syncRecordings()
    }
    for recording in recordings where recording.isComplete && recording.savedOnPhoneAt == nil && !recording.parts.isEmpty {
      enqueueTransfer(recording)
    }
  }

  private func restoreInterrupted(_ recording: WatchRecording) {
    activeRecordingID = recording.id
    accumulatedDuration = recording.totalDuration
    elapsed = recording.totalDuration
    activePartIndex = (recording.parts.map(\.index).max() ?? -1) + 1
    nextReminderAt = recording.totalDuration >= 7_200
      ? (floor(recording.totalDuration / 3_600) + 1) * 3_600
      : 7_200
    reminderStage = 0
    isRecording = false
    screen = .interrupted
  }

  private func syncRecordings() {
    recordings = store.recordings
  }
}
