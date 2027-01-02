import AVFoundation
import Foundation

@main
struct WatchRecordingChecks {
  @MainActor static func main() async throws {
    let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    try await interruptionKeepsPartWhenCurrentTimeIsZero(root)
    try await resumeDoesNotOverwritePreviousFile(root)
    try await rotationPreparesNextBeforeStopping(root)
    try await rotationFailureKeepsCurrentPart(root)
    try corruptIndexRecoversPlayableAudio(root)
    try midPartCrashRecoversExistingParts(root)
    try await incompleteRecordingWithAudioIsRecovered(root)
    try await twoQuickStartsCreateOneRecording(root)
    try await nextRecordingStartsAfterSaveWithoutClose(root)
    try await nextRecordingStartsAfterSaveFailureClose(root)
    try await resumeWithUnreadablePartKeepsFileAndPlansReadableParts(root)
    try await allUnreadableRecordingIsNotSaved(root)
    try await rotationAfterFinishDoesNotStartRecording(root)
    try await transferFinishedForAnotherRecordingDoesNotMix(root)
    try await unreadableOnlyRecordingDoesNotBlockNewRecording(root)
    try await unreadableOnlyRecordingOnLaunchDoesNotInterrupt(root)
    try await saveFailedWithoutClosingStartsNextAndRetriesOld(root)
    try await interruptionSaveFailureReturnsInterruptedAndCanContinue(root)
    try await rotationAfterRecorderStoppedIncludesCurrentPart(root)
    try await unusedPreparedFileIsRemovedAfterRotationFailure(root)
    try backupExclusion(root)
    print("WatchRecordingChecks: passed (interruption with currentTime 0, resume keeps previous file, prepare-before-stop rotation, rotation failure keeps current part, corrupt index recovery, mid-part recovery, empty incomplete cleanup, double-start guard, next recording after save/failure close, unreadable part resume/plan/ack retention, unreadable-only finish refusal, rotation after finish, pending failed recording isolation, unreadable-only new recording/launch, save failure without close, interrupted save retry, rotation after stop, prepared file cleanup, backup exclusion)")
  }

  @MainActor static func makeEngine(_ root: URL, _ name: String) -> (WatchRecordingEngine, FakeWatchRecorder, WatchRecordingStore) {
    let store = WatchRecordingStore(root: root.appendingPathComponent("\(name)-store", isDirectory: true))
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(
      store: store,
      recorder: recorder,
      durationProvider: { _ in 5.0 }
    )
    return (engine, recorder, store)
  }

  @MainActor static func interruptionKeepsPartWhenCurrentTimeIsZero(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "interrupt-zero")
    let id = try engine.startNewRecording()
    recorder.currentTime = 0
    _ = await engine.interrupt()
    let recording = store.recording(id: id)
    expect(recording?.parts.count == 1)
    expect(recording?.parts.first?.duration == 5.0)
    expect(recording?.parts.first?.fileName == "part-000.m4a")
    expect(recorder.deactivateCalls == 1)
    expect(FileManager.default.fileExists(atPath: store.audioURL(recordingID: id, fileName: "part-000.m4a").path))
  }

  @MainActor static func resumeDoesNotOverwritePreviousFile(_ root: URL) async throws {
    let (engine, _, store) = makeEngine(root, "resume")
    let id = try engine.startNewRecording()
    let firstURL = store.audioURL(recordingID: id, fileName: "part-000.m4a")
    try Data("first-part".utf8).write(to: firstURL, options: .atomic)
    _ = await engine.interrupt()
    let second = try engine.resume(recordingID: id)
    expect(second.index == 1)
    expect(second.url.lastPathComponent == "part-001.m4a")
    expect(try Data(contentsOf: firstURL) == Data("first-part".utf8))
    _ = await engine.interrupt()
    let recording = store.recording(id: id)
    expect(recording?.parts.map(\.fileName) == ["part-000.m4a", "part-001.m4a"])
  }

  @MainActor static func rotationPreparesNextBeforeStopping(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "rotation")
    let id = try engine.startNewRecording()
    recorder.log.removeAll()
    let outcome = await engine.rotatePart()
    guard case .rotated(let start) = outcome else { preconditionFailure("Rotation failed") }
    expect(start.index == 1)
    expect(recorder.log.prefix(3) == ["prepare", "stop", "startPrepared"])
    let recording = store.recording(id: id)
    expect(recording?.parts.count == 1)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
    expect(recordingPartFileExists(store, id, "part-001.m4a"))
  }

  @MainActor static func rotationFailureKeepsCurrentPart(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "rotation-failure")
    let id = try engine.startNewRecording()
    recorder.failNextPrepare = true
    let outcome = await engine.rotatePart()
    guard case .failed = outcome else { preconditionFailure("Expected rotation failure") }
    expect(recorder.deactivateCalls == 1)
    let recording = store.recording(id: id)
    expect(recording?.parts.count == 1)
    expect(recording?.parts.first?.duration == 5.0)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
  }

  static func corruptIndexRecoversPlayableAudio(_ root: URL) throws {
    let storeRoot = root.appendingPathComponent("corrupt-index", isDirectory: true)
    let id = UUID()
    let folder = storeRoot.appendingPathComponent(id.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let audio = folder.appendingPathComponent("part-000.m4a")
    try writeTone(to: audio, seconds: 0.2)
    try Data("not json".utf8).write(to: storeRoot.appendingPathComponent("index.json"))
    let store = WatchRecordingStore(root: storeRoot)
    let backups = try FileManager.default.contentsOfDirectory(atPath: storeRoot.path)
      .filter { $0.hasPrefix("index.unreadable-") }
    expect(backups.count == 1)
    expect(store.recording(id: id)?.parts.count == 1)
    expect(store.recording(id: id)?.isComplete == false)
    expect(FileManager.default.fileExists(atPath: audio.path))
    let saved = try JSONDecoder().decode([WatchRecording].self,
      from: Data(contentsOf: storeRoot.appendingPathComponent("index.json")))
    expect(saved.count == 1)
  }

  static func midPartCrashRecoversExistingParts(_ root: URL) throws {
    let storeRoot = root.appendingPathComponent("mid-part", isDirectory: true)
    let id = UUID()
    let folder = storeRoot.appendingPathComponent(id.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let first = folder.appendingPathComponent("part-000.m4a")
    let second = folder.appendingPathComponent("part-001.m4a")
    try writeTone(to: first, seconds: 0.2)
    try writeTone(to: second, seconds: 0.2)
    let started = Date(timeIntervalSince1970: 1_800_000_000)
    let known = WatchRecording(
      id: id,
      startedAt: started,
      title: "Apple Watchの録音",
      parts: [WatchRecordingPart(index: 0, startedAt: started, duration: 0.2, fileName: "part-000.m4a")],
      isComplete: false,
      savedOnWatchAt: nil,
      savedOnPhoneAt: nil
    )
    try JSONEncoder().encode([known]).write(to: storeRoot.appendingPathComponent("index.json"))
    let store = WatchRecordingStore(root: storeRoot)
    let recovered = store.recording(id: id)
    expect(recovered?.parts.count == 2)
    expect(recovered?.parts.map(\.fileName) == ["part-000.m4a", "part-001.m4a"])
    expect((recovered?.parts[1].duration ?? 0) > 0)
  }

  @MainActor static func incompleteRecordingWithAudioIsRecovered(_ root: URL) async throws {
    let storeRoot = root.appendingPathComponent("empty-incomplete", isDirectory: true)
    let id = UUID()
    let folder = storeRoot.appendingPathComponent(id.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    try writeTone(to: folder.appendingPathComponent("part-000.m4a"), seconds: 0.2)
    let started = Date(timeIntervalSince1970: 1_800_000_100)
    let empty = WatchRecording(
      id: id,
      startedAt: started,
      title: "Apple Watchの録音",
      parts: [],
      isComplete: false,
      savedOnWatchAt: nil,
      savedOnPhoneAt: nil
    )
    try JSONEncoder().encode([empty]).write(to: storeRoot.appendingPathComponent("index.json"))
    let store = WatchRecordingStore(root: storeRoot)
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(store: store, recorder: recorder, durationProvider: { _ in 5.0 })
    let recovered = engine.recoverAfterLaunch()
    expect(recovered?.id == id)
    expect(recovered?.parts.count == 1)
    expect(FileManager.default.fileExists(atPath: folder.appendingPathComponent("part-000.m4a").path))

    let emptyRoot = root.appendingPathComponent("empty-no-audio", isDirectory: true)
    let emptyID = UUID()
    let emptyFolder = emptyRoot.appendingPathComponent(emptyID.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: emptyFolder, withIntermediateDirectories: true)
    let emptyRecord = WatchRecording(
      id: emptyID,
      startedAt: started,
      title: "Apple Watchの録音",
      parts: [],
      isComplete: false,
      savedOnWatchAt: nil,
      savedOnPhoneAt: nil
    )
    try JSONEncoder().encode([emptyRecord]).write(to: emptyRoot.appendingPathComponent("index.json"))
    let emptyStore = WatchRecordingStore(root: emptyRoot)
    let emptyEngine = WatchRecordingEngine(store: emptyStore, recorder: FakeWatchRecorder(), durationProvider: { _ in 5.0 })
    expect(emptyEngine.recoverAfterLaunch() == nil)
    expect(emptyStore.recordings.isEmpty)
    expect(!FileManager.default.fileExists(atPath: emptyFolder.path))
  }

  @MainActor static func twoQuickStartsCreateOneRecording(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "double-start")
    let first = try engine.startNewRecording()
    do {
      _ = try engine.startNewRecording()
      preconditionFailure("Second start should be rejected")
    } catch WatchRecordingEngineError.alreadyRecording {
      // expected
    }
    expect(recorder.startCalls == 1)
    expect(store.recordings.count == 1)
    expect(store.recordings[0].id == first)
  }

  @MainActor static func nextRecordingStartsAfterSaveWithoutClose(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "start-after-save")
    let first = try engine.startNewRecording()
    guard case .saved(let saved) = await engine.finishRecording() else {
      preconditionFailure("First recording should save")
    }
    expect(saved.id == first)
    expect(engine.currentRecordingID == nil)
    let second = try engine.startNewRecording()
    expect(second != first)
    expect(recorder.isRecording)
    expect(store.recording(id: first)?.isComplete == true)
    expect(store.recording(id: second)?.isComplete == false)
  }

  @MainActor static func nextRecordingStartsAfterSaveFailureClose(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "start-after-save-failure")
    let first = try engine.startNewRecording()
    _ = await engine.finalizeCurrentPart(deactivate: true)
    store.failNextSave = true
    guard case .saveFailed(let failed) = await engine.finishRecording() else {
      preconditionFailure("Expected injected save failure")
    }
    expect(failed.id == first)
    expect(engine.currentRecordingID == first)
    expect(engine.pendingFailedRecording?.id == first)
    engine.clearActive()
    expect(engine.currentRecordingID == nil)
    expect(engine.isPendingFailed(recordingID: first))

    let second = try engine.startNewRecording()
    expect(second != first)
    expect(recorder.isRecording)
    expect(store.recording(id: first)?.isComplete == false)

    let retried = engine.retryPendingFailedRecordings()
    expect(retried.map(\.id) == [first])
    expect(store.recording(id: first)?.isComplete == true)
    expect(!engine.isPendingFailed(recordingID: first))
    expect(engine.currentRecordingID == second)
    expect(store.recording(id: second)?.isComplete == false)
  }

  @MainActor static func resumeWithUnreadablePartKeepsFileAndPlansReadableParts(_ root: URL) async throws {
    let store = WatchRecordingStore(root: root.appendingPathComponent("unreadable-part-store", isDirectory: true))
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(
      store: store,
      recorder: recorder,
      durationProvider: { url in
        switch url.lastPathComponent {
        case "part-000.m4a": return 2.0
        case "part-001.m4a": return nil
        case "part-002.m4a": return 3.0
        default: return 1.0
        }
      }
    )
    let id = try engine.startNewRecording()
    _ = await engine.interrupt()
    _ = try engine.resume(recordingID: id)
    _ = await engine.interrupt()
    let afterUnreadable = store.recording(id: id)
    expect(afterUnreadable?.parts.map(\.isReadable) == [true, false])
    expect(afterUnreadable?.parts.map(\.fileName) == ["part-000.m4a", "part-001.m4a"])
    expect(recordingPartFileExists(store, id, "part-001.m4a"))

    _ = try engine.resume(recordingID: id)
    guard case .saved(let saved) = await engine.finishRecording() else {
      preconditionFailure("Recording with one unreadable part should still save")
    }
    expect(saved.parts.map(\.isReadable) == [true, false, true])
    expect(saved.totalDuration == 5.0)
    expect(recordingPartFileExists(store, id, "part-001.m4a"))

    let directory = store.directory(for: id)
    let plan = WatchTransferPlan.items(for: saved, directory: directory)
    expect(plan.map(\.metadata.partIndex) == [0, 1])
    expect(plan.map(\.metadata.partCount) == [2, 2])
    expect(plan.map(\.metadata.isFinal) == [false, true])
    expect(plan.map(\.sourcePartIndex) == [0, 2])
    expect(plan.map(\.url.lastPathComponent) == ["part-000.m4a", "part-002.m4a"])

    store.deleteAudio(for: saved)
    expect(!recordingPartFileExists(store, id, "part-000.m4a"))
    expect(!recordingPartFileExists(store, id, "part-002.m4a"))
    expect(recordingPartFileExists(store, id, "part-001.m4a"))
  }

  @MainActor static func allUnreadableRecordingIsNotSaved(_ root: URL) async throws {
    let store = WatchRecordingStore(root: root.appendingPathComponent("all-unreadable-store", isDirectory: true))
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(store: store, recorder: recorder, durationProvider: { _ in nil })
    let id = try engine.startNewRecording()
    guard case .unreadable(let recording) = await engine.finishRecording() else {
      preconditionFailure("All-unreadable recording must not be saved")
    }
    expect(recording.id == id)
    expect(recording.isComplete == false)
    expect(store.recording(id: id)?.isComplete == false)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
    expect(engine.currentRecordingID == id)
  }

  @MainActor static func rotationAfterFinishDoesNotStartRecording(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "rotate-after-finish")
    let id = try engine.startNewRecording()
    guard case .saved = await engine.finishRecording() else {
      preconditionFailure("Recording should save")
    }
    let startsBefore = recorder.startPreparedCalls
    let partsBefore = store.recording(id: id)?.parts.count ?? 0
    guard case .failed = await engine.rotatePart() else {
      preconditionFailure("Rotation after finish must fail")
    }
    expect(recorder.startPreparedCalls == startsBefore)
    expect(!recorder.isRecording)
    expect(store.recording(id: id)?.parts.count == partsBefore)
    expect(engine.currentRecordingID == nil)

    let (interruptedEngine, interruptedRecorder, interruptedStore) = makeEngine(root, "rotate-after-interrupt")
    let interruptedID = try interruptedEngine.startNewRecording()
    _ = await interruptedEngine.interrupt()
    let interruptedParts = interruptedStore.recording(id: interruptedID)?.parts.count ?? 0
    guard case .failed = await interruptedEngine.rotatePart() else {
      preconditionFailure("Rotation after interruption must fail")
    }
    expect(!interruptedRecorder.isRecording)
    expect(interruptedStore.recording(id: interruptedID)?.parts.count == interruptedParts)
  }

  @MainActor static func transferFinishedForAnotherRecordingDoesNotMix(_ root: URL) async throws {
    let (engine, _, store) = makeEngine(root, "pending-mix")
    let first = try engine.startNewRecording()
    _ = await engine.finalizeCurrentPart(deactivate: true)
    store.failNextSave = true
    guard case .saveFailed = await engine.finishRecording() else {
      preconditionFailure("Expected save failure")
    }
    engine.clearActive()
    expect(engine.isPendingFailed(recordingID: first))

    let second = try engine.startNewRecording()
    guard case .rotated = await engine.rotatePart() else {
      preconditionFailure("Second recording should rotate")
    }
    expect(engine.currentRecordingID == second)

    // A transfer completion for the active second recording must update the
    // second recording, not the pending failed first recording.
    engine.markPartDelivered(recordingID: second, partIndex: 0)
    expect(store.recording(id: second)?.parts.first?.deliveredAt != nil)
    expect(store.recording(id: first)?.parts.first?.deliveredAt == nil)

    engine.markPartDelivered(recordingID: first, partIndex: 0)
    expect(store.recording(id: first)?.parts.first?.deliveredAt != nil)
    expect(store.recording(id: second)?.parts.first?.deliveredAt != nil)
  }

  @MainActor static func unreadableOnlyRecordingDoesNotBlockNewRecording(_ root: URL) async throws {
    let store = WatchRecordingStore(root: root.appendingPathComponent("unreadable-only-start-store", isDirectory: true))
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(store: store, recorder: recorder, durationProvider: { _ in nil })
    let first = try engine.startNewRecording()
    guard case .unreadable = await engine.finishRecording() else {
      preconditionFailure("Unreadable-only recording must not save")
    }
    expect(engine.interruptedRecordingForPresentation() == nil)
    engine.clearActive()
    let second = try engine.startNewRecording()
    expect(second != first)
    expect(recorder.isRecording)
    expect(store.recording(id: first)?.isComplete == false)
    expect(recordingPartFileExists(store, first, "part-000.m4a"))
    expect(engine.interruptedRecordingForPresentation() == nil)
  }

  @MainActor static func unreadableOnlyRecordingOnLaunchDoesNotInterrupt(_ root: URL) async throws {
    let storeRoot = root.appendingPathComponent("unreadable-only-launch-store", isDirectory: true)
    let id = UUID()
    let folder = storeRoot.appendingPathComponent(id.uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let unreadable = folder.appendingPathComponent("part-000.m4a")
    try Data("not-audio".utf8).write(to: unreadable, options: .atomic)
    let store = WatchRecordingStore(root: storeRoot)
    expect(store.recording(id: id)?.parts.map(\.isReadable) == [false])
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(store: store, recorder: recorder, durationProvider: { _ in 5.0 })
    expect(engine.recoverAfterLaunch() == nil)
    expect(engine.currentRecordingID == nil)
    expect(engine.interruptedRecordingForPresentation() == nil)
    let newID = try engine.startNewRecording()
    expect(newID != id)
    expect(recorderIsRecording(recorder))
    expect(FileManager.default.fileExists(atPath: unreadable.path))
    expect(store.recording(id: id)?.parts.map(\.isReadable) == [false])
  }

  @MainActor static func saveFailedWithoutClosingStartsNextAndRetriesOld(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "save-failed-no-close")
    let first = try engine.startNewRecording()
    _ = await engine.finalizeCurrentPart(deactivate: true)
    store.failNextSave = true
    guard case .saveFailed = await engine.finishRecording() else {
      preconditionFailure("Expected save failure")
    }
    expect(engine.currentRecordingID == first)
    let second = try engine.startNewRecording()
    expect(second != first)
    expect(recorder.isRecording)
    expect(engine.currentRecordingID == second)
    expect(engine.isPendingFailed(recordingID: first))
    expect(store.recording(id: first)?.isComplete == false)
    let retried = engine.retryPendingFailedRecordings()
    expect(retried.map(\.id) == [first])
    expect(store.recording(id: first)?.isComplete == true)
    expect(engine.currentRecordingID == second)
  }

  @MainActor static func interruptionSaveFailureReturnsInterruptedAndCanContinue(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "interrupted-save-failure")
    let id = try engine.startNewRecording()
    store.failNextSave = true
    _ = await engine.interrupt()
    expect(engine.currentRecordingID == id)
    expect(store.recording(id: id)?.parts.isEmpty == true)
    let interrupted = engine.interruptedRecordingForPresentation()
    expect(interrupted?.id == id)
    expect(interrupted?.parts.map(\.fileName) == ["part-000.m4a"])
    expect(interrupted?.isComplete == false)
    expect(engine.retryPendingFailedRecordings().isEmpty)
    expect(store.recording(id: id)?.isComplete == false)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))

    engine.restoreInterrupted(interrupted!)
    _ = try engine.resume(recordingID: id)
    guard case .saved(let saved) = await engine.finishRecording() else {
      preconditionFailure("Interrupted recording should save after retry")
    }
    expect(saved.id == id)
    expect(saved.parts.map(\.fileName) == ["part-000.m4a", "part-001.m4a"])
    expect(recorder.startCalls == 2)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
    expect(engine.interruptedRecordingForPresentation() == nil)
  }

  @MainActor static func rotationAfterRecorderStoppedIncludesCurrentPart(_ root: URL) async throws {
    let (engine, recorder, store) = makeEngine(root, "rotation-after-stop")
    let id = try engine.startNewRecording()
    recorder.isRecording = false
    guard case .failed = await engine.rotatePart() else {
      preconditionFailure("Rotation after recorder stopped must fail")
    }
    expect(recorder.deactivateCalls == 1)
    let recording = store.recording(id: id)
    expect(recording?.parts.map(\.fileName) == ["part-000.m4a"])
    expect(recording?.parts.first?.isReadable == true)
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
  }

  @MainActor static func unusedPreparedFileIsRemovedAfterRotationFailure(_ root: URL) async throws {
    let storeRoot = root.appendingPathComponent("unused-prepared-store", isDirectory: true)
    let store = WatchRecordingStore(root: storeRoot)
    let recorder = FakeWatchRecorder()
    let engine = WatchRecordingEngine(store: store, recorder: recorder, durationProvider: { _ in 5.0 })
    let id = try engine.startNewRecording()
    recorder.failNextStartPrepared = true
    guard case .failed = await engine.rotatePart() else {
      preconditionFailure("Rotation should fail")
    }
    expect(recordingPartFileExists(store, id, "part-000.m4a"))
    expect(!recordingPartFileExists(store, id, "part-001.m4a"))
    expect(store.recording(id: id)?.parts.map(\.fileName) == ["part-000.m4a"])

    let relaunchedStore = WatchRecordingStore(root: storeRoot)
    let relaunched = relaunchedStore.recording(id: id)
    expect(relaunched?.parts.map(\.fileName) == ["part-000.m4a"])
    expect(relaunched?.parts.allSatisfy(\.isReadable) == true)
    expect(!FileManager.default.fileExists(
      atPath: relaunchedStore.audioURL(recordingID: id, fileName: "part-001.m4a").path
    ))
  }

  static func backupExclusion(_ root: URL) throws {
    let storeRoot = root.appendingPathComponent("backup-exclusion", isDirectory: true)
    _ = WatchRecordingStore(root: storeRoot)
    let values = try storeRoot.resourceValues(forKeys: [.isExcludedFromBackupKey])
    expect(values.isExcludedFromBackup == true)
  }

  static func recordingPartFileExists(_ store: WatchRecordingStore, _ id: UUID, _ name: String) -> Bool {
    FileManager.default.fileExists(atPath: store.audioURL(recordingID: id, fileName: name).path)
  }

  static func recorderIsRecording(_ recorder: FakeWatchRecorder) -> Bool {
    recorder.isRecording
  }

  static func writeTone(to url: URL, seconds: Double) throws {
    try? FileManager.default.removeItem(at: url)
    let settings: [String: Any] = [
      AVFormatIDKey: kAudioFormatMPEG4AAC,
      AVSampleRateKey: 44_100.0,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: 64_000,
    ]
    let file = try AVAudioFile(forWriting: url, settings: settings)
    let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    let frames = AVAudioFrameCount(44_100 * seconds)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
    buffer.frameLength = frames
    let channel = buffer.floatChannelData![0]
    for i in 0..<Int(frames) {
      channel[i] = Float(0.2 * sin(2.0 * Double.pi * 440.0 * Double(i) / 44_100.0))
    }
    try file.write(from: buffer)
  }

  static func expect(_ value: Bool, file: StaticString = #fileID, line: UInt = #line) {
    precondition(value, file: file, line: line)
  }
}

final class FakeWatchRecorder: WatchAudioRecording {
  var isRecording = false
  var currentTime: TimeInterval = 0
  var currentURL: URL?
  var onUnexpectedStop: ((Error?) -> Void)?

  var startCalls = 0
  var prepareCalls = 0
  var stopCalls = 0
  var startPreparedCalls = 0
  var deactivateCalls = 0
  var failNextPrepare = false
  var failNextStartPrepared = false
  var log: [String] = []

  private var prepared: WatchRecorderStart?
  private var preparedRecorderURL: URL?

  func start(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart {
    startCalls += 1
    log.append("start")
    let start = try freeStart(partIndex: partIndex, directory: directory)
    try Data("audio-\(start.index)".utf8).write(to: start.url, options: .atomic)
    currentURL = start.url
    currentTime = 0
    isRecording = true
    return start
  }

  func prepare(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart {
    prepareCalls += 1
    log.append("prepare")
    if failNextPrepare {
      failNextPrepare = false
      throw FakeRecorderError.cannotStart
    }
    let start = try freeStart(partIndex: partIndex, directory: directory)
    try Data("audio-\(start.index)".utf8).write(to: start.url, options: .atomic)
    prepared = start
    preparedRecorderURL = start.url
    return start
  }

  func startPrepared() throws -> WatchRecorderStart {
    startPreparedCalls += 1
    log.append("startPrepared")
    guard let prepared else { throw FakeRecorderError.cannotStart }
    if failNextStartPrepared {
      failNextStartPrepared = false
      throw FakeRecorderError.cannotStart
    }
    self.prepared = nil
    currentURL = preparedRecorderURL
    preparedRecorderURL = nil
    currentTime = 0
    isRecording = true
    return prepared
  }

  func cancelPrepared() {
    log.append("cancelPrepared")
    if let preparedRecorderURL {
      try? FileManager.default.removeItem(at: preparedRecorderURL)
    }
    prepared = nil
    preparedRecorderURL = nil
  }

  func stop() -> URL? {
    stopCalls += 1
    log.append("stop")
    let url = currentURL
    currentURL = nil
    isRecording = false
    return url
  }

  func updateMeter() -> Double { 0 }

  func deactivateSession() {
    deactivateCalls += 1
    log.append("deactivate")
  }

  private func freeStart(partIndex: Int, directory: URL) throws -> WatchRecorderStart {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var index = partIndex
    var url = directory.appendingPathComponent(String(format: "part-%03d.m4a", index))
    while FileManager.default.fileExists(atPath: url.path) {
      index += 1
      url = directory.appendingPathComponent(String(format: "part-%03d.m4a", index))
    }
    return WatchRecorderStart(index: index, url: url)
  }
}

enum FakeRecorderError: Error { case cannotStart }
