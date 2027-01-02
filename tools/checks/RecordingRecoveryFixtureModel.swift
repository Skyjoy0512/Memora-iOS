import Foundation

@MainActor
final class MemoraModel {
  var store: LocalStore
  var storeURL: URL
  var recordingDraft: RecordingDraft?
  var uncommittedRecordingMeetingID: UUID?
  var uncommittedRecordingEntryID: UUID?
  var isRecoveringRecordingDraft = false
  var isRecording = false
  var isPreparingCapture = false
  var isSavingCapture = false
  var isRestoring = false
  var isStoreProtected = false
  var recordingErrorMessage: String?
  var aiWorkspaceGeneration = UUID()
  var meetings: [Meeting] = [] { didSet { recordsPersistenceRevision &+= 1 } }
  var lifeLogEntries: [LifeLogEntry] = [] { didSet { recordsPersistenceRevision &+= 1 } }
  private(set) var recordsPersistenceRevision: UInt64 = 0
  var spaces: [MemoraSpace] = []
  var beforeCommit: (() async -> Void)?
  var durationCalls = 0
  var performance = RecordingFinalizationPerformanceFixture()
  var recordingURL: URL?
  var recordingStartedAt: Date?
  var recordingSpaceID: UUID?
  var recordingTitle = ""
  var recordingNote = ""
  var recordingMarkers: [RecordingMarker] = []
  var captureEvent: RecordingFinalizationEventFixture?
  var captureSeriesID: String?
  var persistenceFailureMessage: String?
  var hasUnsavedRecording = false
  var isAwaitingUnlockToSaveRecording = false
  var isUnsavedRecordingAlertPresented = false
  var pendingMeetingNavigationID: UUID?
  var isCapturePresented = true
  var recordingInterruptionMessage: String?
  var projectFilingNotice: String?
  var beforeEndActivity: (() async -> Void)?
  var stops = 0
  var processed: [UUID] = []
  var announcements: [String] = []
  var recorder = RecordingFinalizationRecorderFixture()

  func stopRecorder() { stops += 1; isRecording = false }
  func publishMeetingUpdate(_ candidate: [Meeting], at index: Int, previous: Meeting) {
    precondition(meetings.indices.contains(index) && candidate.indices.contains(index))
    precondition(meetings[index] == previous && candidate[index].id == previous.id)
    meetings = candidate
  }
  func endLiveActivity() async { await beforeEndActivity?() }
  func noteRealSaveForSampleCleanup() {}
  func resetRecordingClock() { recordingURL = nil; recordingMarkers = []; recordingSpaceID = nil }
  func meeting(id: UUID) -> Meeting? { meetings.first { $0.id == id } }
  func beginProcessing(_ id: UUID) { processed.append(id) }
  func announce(_ message: String) { announcements.append(message) }
  func processPendingImports() async {}
  func processPendingWatchAudioImports() async {}
  func presentPendingSampleCleanupIfNeeded() {}
  func openSavedMeeting(_ id: UUID) {}

  enum StorageKey {
    static let recordingDraft = "memoraRecordingDraft"
    static let meetings = "memoraMeetings"
    static let lifeLogEntries = "memoraLifeLogEntries"
  }

  init(storeURL: URL) throws {
    self.storeURL = storeURL
    store = LocalStore(fileURL: storeURL)
    try store.prepare()
    RecordStore.store = store
  }

  func persistInBackground<T: Encodable>(_ value: T, forKey key: String) {
    try! store.write(key, data: RecordStore.encoded(value))
  }

  func persistBatchAsync<Payload: Sendable>(
    removing: [String] = [],
    maximumAttempts: Int = 3,
    snapshot: @escaping @MainActor () -> (payload: Payload, meetings: [Meeting], revision: UInt64),
    build: @escaping @Sendable (Payload) async throws -> [(key: String, data: Data)]
  ) async -> Bool {
    guard !isStoreProtected else { return false }
    let captured = snapshot()
    for _ in 0..<max(1, maximumAttempts) {
      guard !Task.isCancelled else { return false }
      do {
        var writes = try await build(captured.payload)
        if !Task.isCancelled {
          await beforeCommit?()
        }
        // The fixture mirrors the production cancellation boundary: a waiter
        // cancelled after writer admission still observes the committed write.
        writes.append((key: "memoraMeetings", data: try RecordStore.encoded(captured.meetings)))
        try store.applyBatch(writes: writes, removing: removing)
        return true
      } catch is CancellationError {
        return false
      } catch {
        return false
      }
    }
    return false
  }

  // Memo insertion is a boundary fixture; separate Journal checks execute the
  // real editor. Its codec and the SQLite commit/removal here are real.
  func addLifeLogEntry(id: UUID, kind: LifeLogKind, title: String, summary: String, createdAt: Date,
                      photoData: Data?, eventDate: Date?, locationName: String?, removingDraft: String? = nil) -> Bool {
    let entry = LifeLogEntry(id: id, createdAt: createdAt, title: title, summary: summary,
      source: .iphone, meetingID: nil, kind: kind)
    let candidate = [entry] + lifeLogEntries
    do {
      try store.applyBatch(writes: [(StorageKey.lifeLogEntries, try RecordStore.encoded(candidate))],
                           removing: removingDraft.map { [$0] } ?? [])
      lifeLogEntries = candidate
      return true
    } catch { return false }
  }
}

struct RecordingFinalizationPerformanceFixture {
  func record(_ name: String, milliseconds: Double) {}
}

struct RecordingFinalizationEventFixture { var id: String }

@MainActor
final class RecordingFinalizationRecorderFixture {
  var writerManifest: RecordingAudioManifest?
  func stopContinuous() async -> RecordingAudioManifest? { writerManifest }
}
