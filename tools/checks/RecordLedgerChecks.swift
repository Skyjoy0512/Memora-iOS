import Foundation
import SQLite3

@main
@MainActor
struct RecordLedgerChecks {
  struct FixtureRecord: Codable, Equatable {
    var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
  }

  static func main() async throws {
    try LocalStore.shared.prepare()
    try await backfillUsesExistingDates()
    try await unchangedSaveDoesNotAdvance()
    try await editAdvancesOnlyChangedRecord()
    try await reorderDoesNotAdvance()
    try await trashMoveAndRestoreKeepAlive()
    try await permanentDeleteMarksDeleted()
    try await directDeleteAndUndo()
    try meetingLedgerTracksArchiveAndTrash()
    try restoreUsesRecordTimestampsAndClearsDeletion()
    try legacyUserDefaultsImportUsesRecordTimestamps()
    print("RecordLedgerChecks: passed (existing-date backfill, unchanged save, edit, reorder, trash move/restore, permanent delete, undo, meeting archive, restore record timestamps and tombstone clearing, legacy import timestamps)")
  }

  static func reset() throws {
    try sql("DELETE FROM documents; DELETE FROM record_ledger;")
    RecordArchiveTransaction.resetInMemoryState()
    _ = RecordStore.loadMeetings()
  }

  static func backfillUsesExistingDates() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let folder = FixtureRecord(id: UUID(), title: "古いフォルダ", createdAt: old, updatedAt: old.addingTimeInterval(60))
    try LocalStore.shared.write(RecordKind.folder.collectionKey,
      data: try JSONEncoder().encode([folder]))
    let personID = UUID()
    let person = Data("{\"id\":\"\(personID.uuidString)\",\"name\":\"古い人物\"}".utf8)
    try LocalStore.shared.write(RecordKind.person.collectionKey,
      data: Data("[" .utf8) + person + Data("]".utf8))
    let before = Date()
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    let rows = try ledger()
    let folderRow = rows.first { $0.kind == .folder && $0.id == folder.id }
    precondition(folderRow?.updatedAt == folder.updatedAt, "Backfill must use updatedAt, not migration time")
    precondition(folderRow?.updatedAt != before)
    let personRow = rows.first { $0.kind == .person && $0.id == personID }
    precondition(personRow?.updatedAt == Date(timeIntervalSince1970: 0),
                 "A legacy record without any date must not use migration time")
    precondition(rows.allSatisfy { $0.deletedAt == nil })
  }

  static func unchangedSaveDoesNotAdvance() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let folder = FixtureRecord(id: UUID(), title: "変わらない", createdAt: old, updatedAt: old)
    let data = try JSONEncoder().encode([folder])
    try LocalStore.shared.write(RecordKind.folder.collectionKey, data: data)
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    let before = try ledger().first { $0.kind == .folder && $0.id == folder.id }!
    try RecordStore.commitNow(writes: [(RecordKind.folder.collectionKey, data)], removing: [])
    let after = try ledger().first { $0.kind == .folder && $0.id == folder.id }!
    precondition(after.updatedAt == before.updatedAt, "An unchanged save advanced updatedAt")
  }

  static func editAdvancesOnlyChangedRecord() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let first = FixtureRecord(id: UUID(), title: "A", createdAt: old, updatedAt: old)
    let second = FixtureRecord(id: UUID(), title: "B", createdAt: old, updatedAt: old)
    try LocalStore.shared.write(RecordKind.folder.collectionKey,
      data: try JSONEncoder().encode([first, second]))
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    var changed = first
    changed.title = "Aを直した"
    let commitStarted = Date()
    try RecordStore.commitNow(writes: [
      (RecordKind.folder.collectionKey, try JSONEncoder().encode([changed, second]))
    ], removing: [])
    let rows = try ledger()
    let firstRow = rows.first { $0.id == first.id }!
    let secondRow = rows.first { $0.id == second.id }!
    precondition(firstRow.updatedAt >= commitStarted, "Edited record did not advance")
    precondition(secondRow.updatedAt == old, "Unchanged record advanced")
  }

  static func reorderDoesNotAdvance() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let first = FixtureRecord(id: UUID(), title: "A", createdAt: old, updatedAt: old)
    let second = FixtureRecord(id: UUID(), title: "B", createdAt: old, updatedAt: old)
    try LocalStore.shared.write(RecordKind.folder.collectionKey,
      data: try JSONEncoder().encode([first, second]))
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    try RecordStore.commitNow(writes: [
      (RecordKind.folder.collectionKey, try JSONEncoder().encode([second, first]))
    ], removing: [])
    let rows = try ledger()
    precondition(rows.allSatisfy { $0.updatedAt == old }, "Reorder changed record timestamps")
  }

  static func trashMoveAndRestoreKeepAlive() async throws {
    try reset()
    let taskID = UUID()
    let task = Data("{\"id\":\"\(taskID.uuidString)\",\"title\":\"宿題\",\"isCompleted\":false}".utf8)
    let active = Data("[".utf8) + task + Data("]".utf8)
    try LocalStore.shared.write(RecordKind.task.collectionKey, data: active)
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    let before = try ledger().first { $0.kind == .task && $0.id == taskID }!
    let trash = Data("[{\"meeting\":{\"id\":\"\(UUID().uuidString)\"},\"tasks\":[{\"id\":\"\(taskID.uuidString)\"}],\"lifeLogEntries\":[]}]".utf8)
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, Data("[]".utf8)),
      ("memoraTrash", trash)
    ], removing: [])
    let trashed = try ledger().first { $0.kind == .task && $0.id == taskID }!
    precondition(trashed.deletedAt == nil, "Moving a task to the trash must not mark it permanently deleted")
    precondition(trashed.updatedAt == before.updatedAt, "Trash move changed content time")
    let restoreStarted = Date()
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, active),
      ("memoraTrash", Data("[]".utf8))
    ], removing: [])
    let restored = try ledger().first { $0.kind == .task && $0.id == taskID }!
    precondition(restored.deletedAt == nil && restored.updatedAt >= restoreStarted,
                 "Restoring from trash did not clear/refresh the ledger")
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, Data("[]".utf8)),
      ("memoraTrash", trash)
    ], removing: [])
    let deleteStarted = Date()
    try RecordStore.commitNow(writes: [("memoraTrash", Data("[]".utf8))], removing: [])
    let deleted = try ledger().first { $0.kind == .task && $0.id == taskID }!
    precondition(deleted.deletedAt != nil && deleted.deletedAt! >= deleteStarted,
                 "Permanent trash removal did not record deletedAt")
    precondition(deleted.updatedAt == deleted.deletedAt)
  }

  static func permanentDeleteMarksDeleted() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let folder = FixtureRecord(id: UUID(), title: "消す", createdAt: old, updatedAt: old)
    try LocalStore.shared.write(RecordKind.folder.collectionKey,
      data: try JSONEncoder().encode([folder]))
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    let started = Date()
    try RecordStore.commitNow(writes: [(RecordKind.folder.collectionKey, Data("[]".utf8))], removing: [])
    let row = try ledger().first { $0.kind == .folder && $0.id == folder.id }!
    precondition(row.deletedAt != nil && row.deletedAt! >= started)
    precondition(row.updatedAt == row.deletedAt)
  }

  static func directDeleteAndUndo() async throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let folder = FixtureRecord(id: UUID(), title: "戻す", createdAt: old, updatedAt: old)
    let data = try JSONEncoder().encode([folder])
    try LocalStore.shared.write(RecordKind.folder.collectionKey, data: data)
    RecordArchiveTransaction.backfillLedgerIfNeeded()
    await RecordStore.flushAsync()
    try RecordStore.commitNow(writes: [(RecordKind.folder.collectionKey, Data("[]".utf8))], removing: [])
    let deleted = try ledger().first { $0.id == folder.id }
    precondition(deleted?.deletedAt != nil)
    let restoreStarted = Date()
    try RecordStore.commitNow(writes: [(RecordKind.folder.collectionKey, data)], removing: [])
    let restored = try ledger().first { $0.id == folder.id }!
    precondition(restored.deletedAt == nil, "Undo did not clear deletedAt")
    precondition(restored.updatedAt >= restoreStarted)
  }

  static func meetingLedgerTracksArchiveAndTrash() throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let id = UUID()
    var meeting = Meeting(id: id, title: "会議", createdAt: old, duration: 1,
                          source: .recording, status: .ready, summary: "", keyPoints: [],
                          decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    meeting.updatedAt = old.addingTimeInterval(10)
    try RecordStore.saveMeetingsNow([meeting])
    let initial = try ledger().first { $0.kind == .meeting && $0.id == id }!
    precondition(initial.updatedAt == meeting.updatedAt, "Meeting migration used wrong time")
    var edited = meeting
    edited.title = "直した会議"
    let editStarted = Date()
    try RecordStore.saveMeetingsNow([edited])
    let afterEdit = try ledger().first { $0.kind == .meeting && $0.id == id }!
    precondition(afterEdit.updatedAt >= editStarted)
    let trash = Data("[{\"meeting\":{\"id\":\"\(id.uuidString)\"},\"tasks\":[],\"lifeLogEntries\":[]}]".utf8)
    try RecordStore.commitNow(writes: [("memoraTrash", trash)], removing: [], meetings: [])
    let trashed = try ledger().first { $0.kind == .meeting && $0.id == id }!
    precondition(trashed.deletedAt == nil, "Trash move marked meeting permanently deleted")
    let restoreStarted = Date()
    try RecordStore.commitNow(writes: [("memoraTrash", Data("[]".utf8))], removing: [], meetings: [edited])
    let restored = try ledger().first { $0.kind == .meeting && $0.id == id }!
    precondition(restored.deletedAt == nil && restored.updatedAt >= restoreStarted)
    try RecordStore.commitNow(writes: [("memoraTrash", trash)], removing: [], meetings: [])
    let deleteStarted = Date()
    try RecordStore.commitNow(writes: [("memoraTrash", Data("[]".utf8))], removing: [])
    let deleted = try ledger().first { $0.kind == .meeting && $0.id == id }!
    precondition(deleted.deletedAt != nil && deleted.deletedAt! >= deleteStarted)
  }

  static func restoreUsesRecordTimestampsAndClearsDeletion() throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    // An existing empty meeting archive means the saved list was empty before restore.
    try RecordStore.saveMeetingsNow([])
    // An existing empty task archive exercises the non-absent archive path.
    try RecordStore.commitNow(writes: [(RecordKind.task.collectionKey, Data("[]".utf8))], removing: [])

    let taskID = UUID(), folderID = UUID(), personID = UUID(), journalID = UUID()
    let sourceID = UUID(), documentID = UUID(), chatID = UUID(), meetingID = UUID()
    try sql("""
      INSERT OR REPLACE INTO record_ledger (kind, record_id, updated_at, deleted_at)
      VALUES ('task', '\(taskID.uuidString.lowercased())', \(old.timeIntervalSince1970), \(old.timeIntervalSince1970));
      """)
    try sql("""
      INSERT OR REPLACE INTO record_ledger (kind, record_id, updated_at, deleted_at)
      VALUES ('meeting', '\(meetingID.uuidString.lowercased())', \(old.timeIntervalSince1970), \(old.timeIntervalSince1970));
      """)

    var trail = TaskTrail()
    trail.createdAt = old
    trail.movedAt = old
    let task = MemoraTask(id: taskID, title: "restored task", isCompleted: false, trail: trail)
    var folder = MemoraSpace(id: folderID, name: "restored folder", symbol: "folder")
    folder.updatedAt = old
    let person = Person(id: personID, name: "restored person")
    let journal = LifeLogEntry(id: journalID, createdAt: old, title: "restored journal",
                               summary: "summary", source: .iphone)
    var source = ProjectSource(id: sourceID, kind: .note, title: "restored source")
    source.createdAt = old
    source.updatedAt = old
    var document = MemoraDocument(id: documentID, title: "restored document", kind: .document)
    document.createdAt = old
    document.updatedAt = old
    var chat = ProjectChatThread(id: chatID, title: "restored chat")
    chat.createdAt = old
    chat.updatedAt = old
    var meeting = Meeting(id: meetingID, title: "restored meeting", createdAt: old, duration: 1,
                          source: .recording, status: .ready, summary: "", keyPoints: [],
                          decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    meeting.updatedAt = old.addingTimeInterval(10)

    let restoreStarted = Date()
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, try RecordStore.encoded([task])),
      (RecordKind.folder.collectionKey, try RecordStore.encoded([folder])),
      (RecordKind.person.collectionKey, try RecordStore.encoded([person])),
      (RecordKind.journal.collectionKey, try RecordStore.encoded([journal])),
      (RecordKind.source.collectionKey, try RecordStore.encoded([source])),
      (RecordKind.document.collectionKey, try RecordStore.encoded([document])),
      (RecordKind.folderChat.collectionKey, try RecordStore.encoded([chat]))
    ], removing: [], meetings: [meeting], timestampPolicy: .recordTime)

    let rows = try ledger()
    func row(_ kind: RecordKind, _ id: UUID) -> RecordLedgerRow {
      guard let row = rows.first(where: { $0.kind == kind && $0.id == id }) else {
        preconditionFailure("Missing restored ledger row for \(kind)")
      }
      return row
    }
    let expected: [(RecordKind, UUID, Date)] = [
      (.task, taskID, old),
      (.folder, folderID, old),
      (.person, personID, Date(timeIntervalSince1970: 0)),
      (.journal, journalID, old),
      (.source, sourceID, old),
      (.document, documentID, old),
      (.folderChat, chatID, old),
      (.meeting, meetingID, old.addingTimeInterval(10))
    ]
    for (kind, id, date) in expected {
      let restored = row(kind, id)
      precondition(restored.updatedAt == date, "Restore used wrong timestamp for \(kind)")
      precondition(restored.deletedAt == nil, "Restore did not clear deletedAt for \(kind)")
      precondition(restored.updatedAt < restoreStarted, "Restore used restore time for \(kind)")
    }
  }

  static func legacyUserDefaultsImportUsesRecordTimestamps() throws {
    try reset()
    let old = Date(timeIntervalSince1970: 1_600_000_000)
    let taskKey = RecordKind.task.collectionKey
    UserDefaults.standard.removeObject(forKey: taskKey)
    defer { UserDefaults.standard.removeObject(forKey: taskKey) }
    let taskID = UUID()
    let ref = old.timeIntervalSinceReferenceDate
    let legacyTask = Data("[{\"id\":\"\(taskID.uuidString)\",\"title\":\"legacy task\",\"isCompleted\":false,\"trail\":{\"createdAt\":\(ref),\"movedAt\":\(ref)}}]".utf8)
    UserDefaults.standard.set(legacyTask, forKey: taskKey)
    let importStarted = Date()
    guard case .data(let imported) = RecordStore.load(taskKey), imported == legacyTask else {
      preconditionFailure("Legacy UserDefaults import did not return the stored bytes")
    }
    let taskRow = try ledger().first { $0.kind == .task && $0.id == taskID }
    precondition(taskRow?.updatedAt == old && taskRow!.updatedAt < importStarted,
                 "UserDefaults import used import time for a task")
    precondition(taskRow?.deletedAt == nil)

    try reset()
    let meetingKey = RecordKind.meeting.collectionKey
    UserDefaults.standard.removeObject(forKey: meetingKey)
    defer { UserDefaults.standard.removeObject(forKey: meetingKey) }
    let meetingID = UUID()
    var meeting = Meeting(id: meetingID, title: "legacy meeting", createdAt: old, duration: 1,
                          source: .recording, status: .ready, summary: "", keyPoints: [],
                          decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    meeting.updatedAt = old.addingTimeInterval(5)
    let legacyMeetings = try JSONEncoder().encode([meeting])
    UserDefaults.standard.set(legacyMeetings, forKey: meetingKey)
    let meetingImportStarted = Date()
    guard case .data(let loadedMeetings) = RecordStore.load(meetingKey), loadedMeetings == legacyMeetings else {
      preconditionFailure("Legacy UserDefaults meeting import failed")
    }
    try RecordStore.saveMeetingsNow([meeting])
    let meetingRow = try ledger().first { $0.kind == .meeting && $0.id == meetingID }
    precondition(meetingRow?.updatedAt == meeting.updatedAt && meetingRow!.updatedAt < meetingImportStarted,
                 "UserDefaults meeting import used import time")
    precondition(meetingRow?.deletedAt == nil)
  }

  static func ledger() throws -> [RecordLedgerRow] {
    guard let rows = LocalStore.shared.ledgerRows() else { preconditionFailure("Ledger unreadable") }
    return rows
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

enum MemoraModel {
  enum StorageKey { static let meetings = "memoraMeetings" }
}

enum MediaFiles {
  static func resolve(_ name: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { nil }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}
