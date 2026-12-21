import Foundation
import SQLite3

@main
@MainActor
struct AsyncPersistenceOrderingChecks {
  static func main() async throws {
    try LocalStore.shared.prepare()
    try await scenario("summary") { model, gate in
      await model.completeSummaryForMeetingB()
    } verify: { model in
      let reopened = try reopen(model)
      guard case .records(let stored) = MeetingArchive.load(reopened) else {
        preconditionFailure("Reopened archive was unreadable")
      }
      precondition(stored.count == 2, "Recording A and meeting B must both survive")
      let a = stored.first { $0.id == model.recordingAID }
      let b = stored.first { $0.id == model.meetingBID }
      precondition(a?.title == "録音A", "Recording A was lost")
      precondition(b?.summary == "Bの最新要約", "A stale recording save overwrote B's completed summary")
      precondition(b?.status == .ready, "B's summary completion status was reverted")
      let jobs: [String] = try document(MemoraModel.StorageKey.pendingSummaryJobs, in: reopened)
      precondition(jobs.isEmpty, "B's summary job was not cleared")
      let tasks: [String] = try document(MemoraModel.StorageKey.tasks, in: reopened)
      precondition(tasks == ["old-task", "summary-task-B"], "B's extracted task was overwritten by A's stale save")
      let entries: [LifeLogEntry] = try document(MemoraModel.StorageKey.lifeLogEntries, in: reopened)
      precondition(entries.contains { $0.id == model.recordingAID } && entries.contains { $0.id == model.meetingBID },
                   "Journal entries for A and B were not both kept")
      try expectDraftRemoved(reopened)
    }
    try await scenario("edit") { model, gate in
      await model.editMeetingB()
    } verify: { model in
      let reopened = try reopen(model)
      guard case .records(let stored) = MeetingArchive.load(reopened) else {
        preconditionFailure("Reopened archive was unreadable")
      }
      precondition(stored.count == 2)
      precondition(stored.first { $0.id == model.recordingAID }?.title == "録音A")
      precondition(stored.first { $0.id == model.meetingBID }?.title == "Bの最新題名",
                   "A stale recording save overwrote B's edited title")
      let entries: [LifeLogEntry] = try document(MemoraModel.StorageKey.lifeLogEntries, in: reopened)
      precondition(entries.contains { $0.id == model.recordingAID })
      try expectDraftRemoved(reopened)
    }
    try await scenario("delete") { model, gate in
      await model.deleteMeetingB()
    } verify: { model in
      let reopened = try reopen(model)
      guard case .records(let stored) = MeetingArchive.load(reopened) else {
        preconditionFailure("Reopened archive was unreadable")
      }
      precondition(stored.count == 1 && stored.first?.id == model.recordingAID && stored.first?.title == "録音A",
                   "A stale recording save resurrected deleted meeting B")
      let trash: [String] = try document(MemoraModel.StorageKey.trash, in: reopened)
      precondition(trash == ["trash-B"], "B's trash entry was not retained")
      let entries: [LifeLogEntry] = try document(MemoraModel.StorageKey.lifeLogEntries, in: reopened)
      precondition(entries.contains { $0.id == model.recordingAID } && !entries.contains { $0.id == model.meetingBID },
                   "B's deleted journal entry was restored or A's entry was lost")
      let tasks: [String] = try document(MemoraModel.StorageKey.tasks, in: reopened)
      precondition(tasks.isEmpty, "B's deleted tasks were restored")
      try expectDraftRemoved(reopened)
    }
    try await cancellationKeepsDraft()
    try await failureKeepsDraft()
    try await protectionDuringBuildKeepsDraft()
    print("AsyncPersistenceOrderingChecks: passed (deterministic detached-build gate; A recording save vs B summary/edit/delete; reload verifies records, jobs, tasks, trash, journal and draft; cancellation, protection and SQLite failure retry; host fixture, real RecordStore/MeetingArchive/LocalStore)")
  }

  static func scenario(_ name: String, runB: @MainActor (MemoraModel, BuildGate) async -> Void,
                       verify: @MainActor (MemoraModel) throws -> Void) async throws {
    try sql("DELETE FROM documents;")
    let model = MemoraModel()
    try model.seed()
    let gate = BuildGate()
    let draftKey = MemoraModel.StorageKey.recordingDraft
    let lifeLogKey = MemoraModel.StorageKey.lifeLogEntries
    let operation = Task { @MainActor in
      await model.persistBatchAsync(removing: [draftKey], snapshot: {
        (payload: model.lifeLogEntries, meetings: model.meetings,
         revision: model.recordsPersistenceRevision)
      }, build: { entries in
        await gate.wait()
        return [(key: lifeLogKey, data: try RecordStore.encoded(entries))]
      })
    }
    await gate.waitUntilEntered()
    let draft = model.recordingDraft
    await runB(model, gate)
    gate.release()
    let committed = await operation.value
    precondition(committed, "\(name): recording save failed after B committed")
    try verify(model)
    precondition(model.recordingDraft == draft, "\(name): draft state changed before acknowledgement")
  }

  static func expectDraftRemoved(_ store: LocalStore) throws {
    guard case .missing = store.readOutcome(MemoraModel.StorageKey.recordingDraft) else {
      preconditionFailure("The recording draft was not removed with the successful recording commit")
    }
  }

  static func reopen(_ model: MemoraModel) throws -> LocalStore {
    let store = LocalStore(fileURL: model.storeURL)
    try store.prepare()
    return store
  }

  static func document<T: Decodable>(_ key: String, in store: LocalStore) throws -> T {
    guard case .data(let data) = store.readOutcome(key) else { preconditionFailure("Missing \(key)") }
    return try JSONDecoder().decode(T.self, from: data)
  }

  static func cancellationKeepsDraft() async throws {
    try sql("DELETE FROM documents;")
    let model = MemoraModel()
    try model.seed()
    let gate = BuildGate()
    let lifeLogKey = MemoraModel.StorageKey.lifeLogEntries
    let draftKey = MemoraModel.StorageKey.recordingDraft
    let operation = Task { @MainActor in
      await model.persistBatchAsync(removing: [draftKey], snapshot: {
        (payload: model.lifeLogEntries, meetings: model.meetings,
         revision: model.recordsPersistenceRevision)
      }, build: { entries in
        await gate.wait()
        return [(key: lifeLogKey, data: try RecordStore.encoded(entries))]
      })
    }
    await gate.waitUntilEntered()
    operation.cancel()
    gate.release()
    let committed = await operation.value
    precondition(!committed, "Cancelled recording save reported success")
    let reopened = try reopen(model)
    guard case .data(let draftData) = reopened.readOutcome(draftKey),
          let draft = try? JSONDecoder().decode(MemoraModel.RecordingDraft.self, from: draftData) else {
      preconditionFailure("Cancelled recording save removed the recovery draft")
    }
    precondition(draft.id == model.recordingAID)
    guard case .records(let stored)? = Optional(MeetingArchive.load(reopened)) else {
      preconditionFailure("Unexpected archive state after cancellation")
    }
    precondition(!stored.contains { $0.id == model.recordingAID })
  }

  static func failureKeepsDraft() async throws {
    try sql("DELETE FROM documents;")
    let model = MemoraModel()
    try model.seed()
    let draftKey = MemoraModel.StorageKey.recordingDraft
    let lifeLogKey = MemoraModel.StorageKey.lifeLogEntries
    try sql("CREATE TRIGGER reject_recording_save BEFORE INSERT ON documents BEGIN SELECT RAISE(ABORT, 'fixture'); END;")
    let committed = await model.persistBatchAsync(removing: [draftKey], snapshot: {
      (payload: model.lifeLogEntries, meetings: model.meetings,
       revision: model.recordsPersistenceRevision)
    }, build: { entries in
      [(key: lifeLogKey, data: try RecordStore.encoded(entries))]
    })
    precondition(!committed, "Failed recording save reported success")
    let reopened = try reopen(model)
    guard case .data = reopened.readOutcome(draftKey) else {
      preconditionFailure("Failed recording save removed the recovery draft")
    }
    try sql("DROP TRIGGER reject_recording_save;")
    let retried = await model.persistBatchAsync(removing: [draftKey], snapshot: {
      (payload: model.lifeLogEntries, meetings: model.meetings,
       revision: model.recordsPersistenceRevision)
    }, build: { entries in
      [(key: lifeLogKey, data: try RecordStore.encoded(entries))]
    })
    precondition(retried, "Recording save retry after a transient SQLite failure failed")
    try expectDraftRemoved(reopened)
    guard case .records(let stored) = MeetingArchive.load(reopened) else {
      preconditionFailure("Archive unreadable after retry")
    }
    precondition(stored.contains { $0.id == model.recordingAID })
  }

  static func protectionDuringBuildKeepsDraft() async throws {
    try sql("DELETE FROM documents;")
    let model = MemoraModel()
    try model.seed()
    let gate = BuildGate()
    let lifeLogKey = MemoraModel.StorageKey.lifeLogEntries
    let draftKey = MemoraModel.StorageKey.recordingDraft
    let operation = Task { @MainActor in
      await model.persistBatchAsync(removing: [draftKey], snapshot: {
        (payload: model.lifeLogEntries, meetings: model.meetings,
         revision: model.recordsPersistenceRevision)
      }, build: { entries in
        await gate.wait()
        return [(key: lifeLogKey, data: try RecordStore.encoded(entries))]
      })
    }
    await gate.waitUntilEntered()
    model.isStoreProtected = true
    gate.release()
    let committed = await operation.value
    precondition(!committed, "A save that reached a protected store reported success")
    let reopened = try reopen(model)
    guard case .data = reopened.readOutcome(draftKey) else {
      preconditionFailure("Protected-store save removed the recovery draft")
    }
    let entries: [LifeLogEntry] = try document(lifeLogKey, in: reopened)
    precondition(entries.contains { $0.id == model.meetingBID }
      && !entries.contains { $0.id == model.recordingAID },
      "Protected-store save wrote the recording journal entry")
    guard case .records(let stored) = MeetingArchive.load(reopened) else {
      preconditionFailure("Archive unreadable after a protected-store save")
    }
    precondition(stored.count == 1 && stored.first?.id == model.meetingBID,
                 "Protected-store save wrote the recording over the archive")
  }

  static func sql(_ statement: String) throws {
    var db: OpaquePointer?
    let path = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
      .appendingPathComponent("memora-check-shared.sqlite").path
    precondition(sqlite3_open(path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    var error: UnsafeMutablePointer<CChar>?
    let status = sqlite3_exec(db, statement, nil, nil, &error)
    if let error { sqlite3_free(error) }
    precondition(status == SQLITE_OK, "SQLite fixture statement failed")
  }
}

enum MediaFiles {
  static func resolve(_ name: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { nil }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}

@MainActor
final class MemoraModel {
  struct RecordingDraft: Codable, Equatable {
    var id: UUID?
    var fileName: String
    var title: String
    var note: String
    var startedAt: Date
  }
  let storeURL = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    .appendingPathComponent("memora-check-shared.sqlite")
  var isStoreProtected = false
  var persistenceFailurePresentation = PersistenceFailurePresentation()
  var persistenceFailureMessage: String?
  let performance = FixturePerformanceLog()
  var meetings: [Meeting] = [] { didSet { recordsPersistenceRevision &+= 1 } }
  var lifeLogEntries: [LifeLogEntry] = [] { didSet { recordsPersistenceRevision &+= 1 } }
  private(set) var recordsPersistenceRevision: UInt64 = 0
  var spaces: [String] = []
  var documents: [String] = []
  var tasks: [String] = ["old-task"]
  var aiHistory: [String] = []
  var aiMemories: [String] = []
  var pendingMediaDeletions: [String] = []
  var pendingSummaryJobs: [String] = ["job-B"]
  var trashedRecords: [String] = []
  var recordingDraft: MemoraModel.RecordingDraft?

  let meetingBID = UUID()
  let recordingAID = UUID()
  let baseDate = Date(timeIntervalSince1970: 1_750_000_000)

  func seed() throws {
    let b = Meeting(id: meetingBID, title: "Bの元の題名", createdAt: baseDate.addingTimeInterval(10),
                    duration: 120, source: .recording, status: .organizing("要約中"), summary: "Bの元要約",
                    keyPoints: ["B要点"], decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    var bEntry = LifeLogEntry(id: meetingBID, createdAt: baseDate, title: b.title, summary: "B記録",
                              source: .iphone, meetingID: meetingBID)
    bEntry.kind = .memo
    meetings = [b]
    lifeLogEntries = [bEntry]
    let draft = MemoraModel.RecordingDraft(id: recordingAID, fileName: "a.m4a", title: "録音A",
                                           note: "Aメモ", startedAt: baseDate)
    recordingDraft = draft
    let jobs = ["job-B"]
    let initialTasks = ["old-task"]
    guard persistBatch(meetings: meetings, {
      [(key: MemoraModel.StorageKey.tasks, data: try RecordStore.encoded(initialTasks)),
       (key: MemoraModel.StorageKey.pendingSummaryJobs, data: try RecordStore.encoded(jobs)),
       (key: MemoraModel.StorageKey.lifeLogEntries, data: try RecordStore.encoded(self.lifeLogEntries)),
       (key: MemoraModel.StorageKey.recordingDraft, data: try RecordStore.encoded(draft))]
    }) else { preconditionFailure("Seed save failed") }

    var a = Meeting(id: recordingAID, title: "録音A", createdAt: baseDate.addingTimeInterval(20),
                    duration: 90, source: .recording, status: .transcribing(0.12),
                    summary: "録音を保存しました。", keyPoints: [], decisions: [], openQuestions: [],
                    transcript: [], spaceID: nil)
    a.notes = "Aメモ"
    var aEntry = LifeLogEntry(id: recordingAID, createdAt: a.createdAt, title: a.title,
                              summary: "iPhoneで新しい音声を記録しました。", source: .iphone, meetingID: recordingAID)
    aEntry.kind = .memo
    meetings.insert(a, at: 0)
    lifeLogEntries.insert(aEntry, at: 0)
  }

  /// Mirrors MemoraModel+SummaryGeneration's delivery transaction: B's completed
  /// summary, extracted task, and job removal commit together before A resumes.
  func completeSummaryForMeetingB() async {
    guard let index = meetings.firstIndex(where: { $0.id == meetingBID }) else { preconditionFailure() }
    var candidateMeetings = meetings
    candidateMeetings[index].summary = "Bの最新要約"
    candidateMeetings[index].status = .ready
    candidateMeetings[index].updatedAt = baseDate.addingTimeInterval(30)
    let candidateTasks = tasks + ["summary-task-B"]
    let candidateJobs = pendingSummaryJobs.filter { $0 != "job-B" }
    guard persistBatch(meetings: candidateMeetings, {
      [(key: MemoraModel.StorageKey.tasks, data: try RecordStore.encoded(candidateTasks)),
       (key: MemoraModel.StorageKey.pendingSummaryJobs, data: try RecordStore.encoded(candidateJobs))]
    }) else { preconditionFailure("B summary save failed") }
    meetings = candidateMeetings
    tasks = candidateTasks
    pendingSummaryJobs = candidateJobs
  }

  /// Mirrors MemoraModel+Meetings.updateMeeting's ordered commit + publish.
  func editMeetingB() async {
    guard let index = meetings.firstIndex(where: { $0.id == meetingBID }) else { preconditionFailure() }
    var candidateMeetings = meetings
    candidateMeetings[index].title = "Bの最新題名"
    candidateMeetings[index].updatedAt = baseDate.addingTimeInterval(31)
    guard persistBatch(meetings: candidateMeetings, { [] }) else {
      preconditionFailure("B edit save failed")
    }
    meetings = candidateMeetings
  }

  /// Mirrors MemoraModel+Trash.deleteMeeting's single transaction.
  func deleteMeetingB() async {
    guard let index = meetings.firstIndex(where: { $0.id == meetingBID }) else { preconditionFailure() }
    var candidateMeetings = meetings
    candidateMeetings.remove(at: index)
    let candidateTasks = tasks.filter { $0 != "summary-task-B" && $0 != "old-task" }
    let candidateEntries = lifeLogEntries.filter { $0.id != meetingBID }
    let candidateTrash = trashedRecords + ["trash-B"]
    guard persistBatch(meetings: candidateMeetings, {
      [(key: MemoraModel.StorageKey.tasks, data: try RecordStore.encoded(candidateTasks)),
       (key: MemoraModel.StorageKey.lifeLogEntries, data: try RecordStore.encoded(candidateEntries)),
       (key: MemoraModel.StorageKey.trash, data: try RecordStore.encoded(candidateTrash))]
    }) else { preconditionFailure("B delete save failed") }
    meetings = candidateMeetings
    tasks = candidateTasks
    lifeLogEntries = candidateEntries
    trashedRecords = candidateTrash
  }
}

struct FixturePerformanceLog {
  func record(_ name: String, milliseconds: Double, count: Int? = nil) {}
}

enum LLMProvider: String {
  case deepSeek
}

final class BuildGate: @unchecked Sendable {
  private let lock = NSLock()
  private var started = false
  private var released = false
  private var continuation: CheckedContinuation<Void, Never>?

  private func locked<T>(_ body: () -> T) -> T {
    lock.lock()
    defer { lock.unlock() }
    return body()
  }

  func wait() async {
    await withCheckedContinuation { continuation in
      let resumed = locked {
        if released { return true }
        self.continuation = continuation
        started = true
        return false
      }
      if resumed { continuation.resume() }
    }
  }

  func waitUntilEntered() async {
    while !locked({ started }) {
      await Task.yield()
    }
  }

  func release() {
    let continuation = locked {
      released = true
      let pending = self.continuation
      self.continuation = nil
      return pending
    }
    continuation?.resume()
  }
}
