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
  case batteryTooLow(Int)
  case batteryStopped(TimeInterval)
  case storageLowBefore
  case storageStopped(TimeInterval)
  case longRecording
  case saveFailed
  case saveUnreadable
  case startFailed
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
  var debugPartRotationInterval: TimeInterval?
  var debugStorageAvailableBytesOverride: Int64?
  var debugMicPermissionOverride: Bool?
  var isDebugPanelPresented = false
  #endif

  // MARK: - Dependencies

  @ObservationIgnored let store: WatchRecordingStore
  @ObservationIgnored private let recorder: WatchRecorder
  @ObservationIgnored private let engine: WatchRecordingEngine
  @ObservationIgnored let connectivity = WatchTransferManager()
  @ObservationIgnored private let notifications = WatchNotificationScheduler.shared

  // MARK: - Recording state

  @ObservationIgnored private var nextReminderAt: TimeInterval = 7_200
  @ObservationIgnored private var reminderStage = 0
  @ObservationIgnored private var timer: Timer?
  @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
  @ObservationIgnored private var mediaResetObserver: NSObjectProtocol?
  @ObservationIgnored private var pendingQuickEntry = false
  @ObservationIgnored private var hasAppeared = false
  #if DEBUG
  @ObservationIgnored private var didStartDebugRotationTest = false
  #endif
  @ObservationIgnored private var isStartingRecording = false
  @ObservationIgnored private var isRotating = false
  @ObservationIgnored private var isFinishing = false
  @ObservationIgnored private var isHandlingInterruption = false
  @ObservationIgnored private var isStoppingUnexpectedly = false

  private var activeRecordingID: UUID? {
    engine.currentRecordingID
  }

  // MARK: - Lifecycle

  init() {
    let store = WatchRecordingStore()
    let recorder = WatchRecorder()
    self.store = store
    self.recorder = recorder
    self.engine = WatchRecordingEngine(store: store, recorder: recorder)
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
    connectivity.transferFinishedHandler = { [weak self] metadata, error in
      self?.handleTransferFinished(metadata, error: error)
    }
    recorder.onUnexpectedStop = { [weak self] _ in
      Task { @MainActor in
        self?.handleUnexpectedRecorderStop()
      }
    }
    observeInterruptions()
    observeMediaServicesReset()
    recoverAfterLaunch()
  }

  deinit {
    if let interruptionObserver {
      NotificationCenter.default.removeObserver(interruptionObserver)
    }
    if let mediaResetObserver {
      NotificationCenter.default.removeObserver(mediaResetObserver)
    }
  }

  func onAppear() {
    hasAppeared = true
    if pendingQuickEntry {
      pendingQuickEntry = false
      startQuickEntry()
    }
    #if DEBUG
    if !didStartDebugRotationTest,
       ProcessInfo.processInfo.arguments.contains("-watch-rotation-test") {
      didStartDebugRotationTest = true
      debugStartRotationTest()
      Task { @MainActor [weak self] in
        try? await Task.sleep(for: .seconds(8))
        self?.finishRecording()
      }
    }
    #endif
  }

  func handleURL(_ url: URL) {
    guard url.scheme == WatchQuickEntry.urlScheme, url.host == WatchQuickEntry.recordHost else { return }
    if hasAppeared {
      startQuickEntry()
    } else {
      pendingQuickEntry = true
    }
  }

  /// Entry point for the Control Center / Smart Stack / Action Button App Intent.
  func handleQuickRecordIntent() {
    if hasAppeared {
      startQuickEntry()
    } else {
      pendingQuickEntry = true
    }
  }

  // MARK: - Queries

  var unsentCount: Int {
    recordings.filter { $0.savedOnPhoneAt == nil && $0.parts.contains(where: \.isReadable) }.count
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

  private var incompleteRecording: WatchRecording? {
    engine.interruptedRecordingForPresentation()
  }

  private func startQuickEntry() {
    if isRecording {
      screen = .recording
      return
    }
    enqueueRetriedPendingRecordings()
    if let incomplete = incompleteRecording {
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
    guard !isRecording, !isStartingRecording, screen != .saving else { return }
    enqueueRetriedPendingRecordings()
    if let incomplete = incompleteRecording {
      restoreInterrupted(incomplete)
      return
    }
    if !isCharging, let percent = batteryPercent() {
      if percent <= 5 {
        screen = .batteryTooLow(percent)
        return
      }
      if !ignoringLowBattery, percent <= 20 {
        screen = .lowBattery(percent)
        return
      }
    }
    guard hasEnoughStorageToStart() else {
      screen = .storageLowBefore
      return
    }
    isStartingRecording = true
    defer { isStartingRecording = false }
    let granted = await microphoneGranted()
    guard granted else {
      screen = .micUnavailable
      return
    }
    if !isCharging, let percent = batteryPercent(), percent <= 5 {
      screen = .batteryTooLow(percent)
      return
    }
    guard hasEnoughStorageToStart() else {
      screen = .storageLowBefore
      return
    }
    await notifications.ensureAuthorization()
    guard !isRecording, screen != .saving else { return }
    beginNewRecording()
  }

  private func beginNewRecording() {
    let startedAt = Date()
    do {
      let id = try engine.startNewRecording(startedAt: startedAt)
      WKInterfaceDevice.current().play(.start)
      syncRecordings()
      #if DEBUG
      debugLog("WATCH_DEBUG started id=\(id.uuidString)")
      #endif
      elapsed = 0
      voiceLevel = 0
      nextReminderAt = 7_200
      reminderStage = 0
      isRecording = true
      screen = .recording
      startTimer()
      notifications.scheduleTwoHourReminder(after: nextReminderAt)
    } catch WatchRecordingEngineError.alreadyRecording {
      syncRecordings()
      if recorder.isRecording {
        isRecording = true
        screen = .recording
        startTimer()
      } else {
        screen = .startFailed
      }
    } catch {
      recorder.deactivateSession()
      syncRecordings()
      screen = .startFailed
    }
  }

  private func microphoneGranted() async -> Bool {
    #if DEBUG
    if let override = debugMicPermissionOverride { return override }
    #endif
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
    guard isRecording else { return }
    guard recorder.isRecording else {
      handleInterruptionBegan()
      return
    }
    let partTime = recorder.currentTime
    #if DEBUG
    elapsed = debugElapsedOverride ?? (engine.accumulatedDuration + partTime)
    #else
    elapsed = engine.accumulatedDuration + partTime
    #endif
    let raw = recorder.updateMeter()
    voiceLevel = voiceLevel * 0.72 + raw * 0.28

    let rotationInterval: TimeInterval
    #if DEBUG
    rotationInterval = debugPartRotationInterval ?? 900
    #else
    rotationInterval = 900
    #endif
    if partTime >= rotationInterval, !isRotating {
      isRotating = true
      Task { @MainActor in
        await self.rotatePart()
        self.isRotating = false
      }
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

  private func rotatePart() async {
    guard isRecording, !isFinishing, !isHandlingInterruption, !isStoppingUnexpectedly,
          !isStartingRecording else { return }
    let outcome = await engine.rotatePart()
    guard isRecording, !isFinishing, !isHandlingInterruption, !isStoppingUnexpectedly else {
      syncRecordings()
      return
    }
    syncRecordings()
    switch outcome {
    case .rotated:
      isRecording = true
      elapsed = engine.accumulatedDuration
    case .failed:
      stopTimer()
      isRecording = false
      elapsed = engine.accumulatedDuration
      notifications.cancelTwoHourReminder()
      screen = .interrupted
      notifications.notifyInterruption()
      #if DEBUG
      debugLog("WATCH_DEBUG rotation-failed id=\(engine.currentRecordingID?.uuidString ?? "none")")
      #endif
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
    guard screen != .saving, !isFinishing else { return }
    isFinishing = true
    Task { @MainActor in
      await self.performFinishRecording()
      self.isFinishing = false
    }
  }

  private func performFinishRecording() async {
    if isRecording {
      stopTimer()
      isRecording = false
    }
    notifications.cancelTwoHourReminder()
    let outcome = await engine.finishRecording()
    elapsed = engine.accumulatedDuration
    syncRecordings()
    switch outcome {
    case .noRecording, .discarded:
      engine.clearActive()
      screen = .main
    case .saved(let recording):
      enqueueTransfer(recording)
      enqueueRetriedPendingRecordings()
      beginSavingAnimation()
    case .saveFailed:
      screen = .saveFailed
    case .unreadable:
      screen = .saveUnreadable
    }
  }

  func retrySave() {
    guard !isFinishing else { return }
    let outcome = engine.retrySave()
    syncRecordings()
    switch outcome {
    case .saved(let recording):
      enqueueTransfer(recording)
      enqueueRetriedPendingRecordings()
      beginSavingAnimation()
    case .saveFailed:
      screen = .saveFailed
    case .unreadable:
      screen = .saveUnreadable
    case .noRecording, .discarded:
      engine.clearActive()
      screen = .main
    }
  }

  private func enqueueRetriedPendingRecordings() {
    let saved = engine.retryPendingFailedRecordings()
    guard !saved.isEmpty else { return }
    syncRecordings()
    for recording in saved {
      enqueueTransfer(recording)
    }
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
    engine.clearActive()
    screen = .main
    syncRecordings()
  }

  func closeSaveFailure() {
    engine.clearActive()
    screen = .main
    syncRecordings()
  }

  func closeSaveUnreadable() {
    engine.clearActive()
    screen = .main
    syncRecordings()
  }

  func closeStartFailed() {
    engine.clearActiveIfStopped()
    screen = .main
    syncRecordings()
  }

  func handleAppBecameActive() {
    enqueueRetriedPendingRecordings()
    syncRecordings()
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

  private func observeMediaServicesReset() {
    mediaResetObserver = NotificationCenter.default.addObserver(
      forName: AVAudioSession.mediaServicesWereResetNotification,
      object: nil,
      queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        self?.handleInterruptionBegan()
      }
    }
  }

  private func handleUnexpectedRecorderStop() {
    guard isRecording else { return }
    handleInterruptionBegan()
  }

  private func handleInterruptionBegan() {
    guard isRecording, !isHandlingInterruption else { return }
    isHandlingInterruption = true
    Task { @MainActor in
      await self.performInterruption()
      self.isHandlingInterruption = false
    }
  }

  private func performInterruption() async {
    guard isRecording else { return }
    let id = activeRecordingID
    #if DEBUG
    if let id {
      debugLog("WATCH_DEBUG interrupted id=\(id.uuidString) elapsed=\(WatchFormat.elapsed(elapsed))")
    }
    #endif
    stopTimer()
    isRecording = false
    _ = await engine.interrupt()
    elapsed = engine.accumulatedDuration
    syncRecordings()
    notifications.cancelTwoHourReminder()
    screen = .interrupted
    notifications.notifyInterruption()
  }

  func resumeRecording() {
    guard !isRecording, let id = activeRecordingID else { return }
    guard hasEnoughStorageToStart() else {
      screen = .storageLowBefore
      return
    }
    do {
      WKInterfaceDevice.current().play(.start)
      let started = try engine.resume(recordingID: id)
      isRecording = true
      #if DEBUG
      debugLog("WATCH_DEBUG resumed id=\(id.uuidString) part=\(started.index)")
      #endif
      let accumulated = engine.accumulatedDuration
      if nextReminderAt <= accumulated {
        nextReminderAt = accumulated >= 7_200
          ? (floor(accumulated / 3_600) + 1) * 3_600
          : 7_200
      }
      screen = .recording
      startTimer()
      notifications.scheduleTwoHourReminder(after: max(0, nextReminderAt - accumulated))
    } catch {
      recorder.deactivateSession()
      screen = .interrupted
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
      if override <= 5 { stopUnexpectedly(showBattery: true) }
      return
    }
    #endif
    let device = WKInterfaceDevice.current()
    let level = device.batteryLevel
    let state = device.batteryState
    guard level >= 0, level <= 0.05, state != .charging, state != .full else { return }
    stopUnexpectedly(showBattery: true)
  }

  private func stopUnexpectedly(showBattery: Bool) {
    guard isRecording, !isStoppingUnexpectedly else { return }
    isStoppingUnexpectedly = true
    Task { @MainActor in
      await self.performUnexpectedStop(showBattery: showBattery)
      self.isStoppingUnexpectedly = false
    }
  }

  private func performUnexpectedStop(showBattery: Bool) async {
    guard isRecording else { return }
    stopTimer()
    isRecording = false
    notifications.cancelTwoHourReminder()
    let outcome = await engine.finishRecording()
    elapsed = engine.accumulatedDuration
    syncRecordings()
    switch outcome {
    case .saved(let recording):
      enqueueTransfer(recording)
      enqueueRetriedPendingRecordings()
      WKInterfaceDevice.current().play(.success)
      if showBattery {
        notifications.notifyBatteryStopped()
        screen = .batteryStopped(recording.totalDuration)
      } else {
        screen = .storageStopped(recording.totalDuration)
      }
    case .saveFailed:
      screen = .saveFailed
    case .unreadable:
      screen = .saveUnreadable
    case .noRecording, .discarded:
      engine.clearActive()
      screen = .main
    }
  }

  private func checkStorageDuringRecording() {
    guard isRecording else { return }
    if availableStorageBytes() < 5 * 1_024 * 1_024 {
      stopUnexpectedly(showBattery: false)
    }
  }

  private func hasEnoughStorageToStart() -> Bool {
    availableStorageBytes() > 50 * 1_024 * 1_024
  }

  private func availableStorageBytes() -> Int64 {
    #if DEBUG
    if let override = debugStorageAvailableBytesOverride { return override }
    #endif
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
    engine.clearActive()
    screen = .main
    syncRecordings()
  }

  func closeStorageStopped() {
    engine.clearActive()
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

  func closeBatteryTooLow() {
    screen = .main
  }

  // MARK: - Transfer and recovery

  private func enqueueTransfer(_ recording: WatchRecording) {
    let directory = store.directory(for: recording.id)
    connectivity.enqueue(recording: recording, directory: directory)
  }

  private func handleTransferFinished(_ metadata: WatchFileMetadata, error: Error?) {
    guard error == nil else { return }
    engine.markPartDelivered(recordingID: metadata.recordingID, partIndex: metadata.partIndex)
    syncRecordings()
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
      do {
        try store.update(recording)
        store.deleteAudio(for: recording)
      } catch {
        // Keep the audio until the saved state can be persisted.
      }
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
    debugPartRotationInterval = nil
    debugStorageAvailableBytesOverride = nil
    debugMicPermissionOverride = nil
    isDebugPanelPresented = false
  }

  private func resetDebugOverridesForTest() {
    debugBatteryPercentOverride = nil
    debugElapsedOverride = nil
    debugPartRotationInterval = nil
    debugStorageAvailableBytesOverride = nil
    debugMicPermissionOverride = nil
  }

  func debugStartLowBatteryPrompt(percent: Int) {
    resetDebugOverridesForTest()
    debugBatteryPercentOverride = percent
    isDebugPanelPresented = false
  }

  func debugStartBatteryTooLowPrompt() {
    resetDebugOverridesForTest()
    debugBatteryPercentOverride = 5
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugStartBatteryStopTest() {
    resetDebugOverridesForTest()
    isDebugPanelPresented = false
    Task {
      await requestStart(quick: false, ignoringLowBattery: true)
      try? await Task.sleep(for: .milliseconds(500))
      self.debugBatteryPercentOverride = 5
    }
  }

  func debugStartLongRecordingTest() {
    resetDebugOverridesForTest()
    debugElapsedOverride = 7_200
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugStartInterruptionTest() {
    resetDebugOverridesForTest()
    isDebugPanelPresented = false
    Task {
      await requestStart(quick: false, ignoringLowBattery: true)
      try? await Task.sleep(for: .milliseconds(800))
      self.handleInterruptionBegan()
    }
  }

  func debugStartRotationTest() {
    resetDebugOverridesForTest()
    debugPartRotationInterval = 2.0
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugShowStorageLowScreen() {
    resetDebugOverridesForTest()
    debugStorageAvailableBytesOverride = 10 * 1_024 * 1_024
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
  }

  func debugShowMicDeniedScreen() {
    resetDebugOverridesForTest()
    debugMicPermissionOverride = false
    isDebugPanelPresented = false
    Task { await requestStart(quick: false, ignoringLowBattery: true) }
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
    if let incomplete = engine.recoverAfterLaunch() {
      elapsed = incomplete.totalDuration
      nextReminderAt = incomplete.totalDuration >= 7_200
        ? (floor(incomplete.totalDuration / 3_600) + 1) * 3_600
        : 7_200
      reminderStage = 0
      isRecording = false
      screen = .interrupted
      syncRecordings()
    } else {
      syncRecordings()
    }
    for recording in recordings where recording.isComplete && recording.savedOnPhoneAt == nil && !recording.parts.isEmpty {
      enqueueTransfer(recording)
    }
  }

  private func restoreInterrupted(_ recording: WatchRecording) {
    engine.restoreInterrupted(recording)
    elapsed = recording.totalDuration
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
