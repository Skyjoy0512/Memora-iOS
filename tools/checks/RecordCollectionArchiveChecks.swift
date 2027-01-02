import Foundation
import SQLite3
import Synchronization

@main
@MainActor
struct RecordCollectionArchiveChecks {
  static let kinds = RecordKind.allCases.filter { $0 != .meeting }

  static func main() async throws {
    try LocalStore.shared.prepare()
    try await migratesAllLegacyCollectionsAndWritesChangedRows()
    try multiKindCommitIsAtomic()
    try await migrationResumesAndKeepsUnreadableLegacy()
    try await unreadableArchiveProtectsWrites()
    try backupStyleRestoreWritesAllCollections()
    try await realModelEditsPreserveUnchangedLegacyRows()
    try await duplicateLegacyIDsMigrateAndStayEditable()
    try await unreadableLegacyMigrationReportsFailure()
    print("RecordCollectionArchiveChecks: passed (legacy migration for all collections, exact bytes/order/media names, changed-row writes, reorder, add/remove, multi-kind atomic rollback including ledger, interrupted migration retry, unreadable legacy preservation, unreadable archive protection, restore-style writes, real-model legacy defaults keep rows/timestamps, duplicate-ID migration, migration failure reporting)")
  }

  static func reset() throws {
    try sql("DELETE FROM documents; DELETE FROM record_ledger;")
  }

  static func resetAll() throws {
    try sql("DELETE FROM documents; DELETE FROM record_ledger;")
    RecordArchiveTransaction.resetInMemoryState()
  }

  static func payload(id: UUID, title: String, timestamp: Date, includeDate: Bool = true, future: Bool = true) throws -> Data {
    var object: [String: Any] = ["id": id.uuidString, "title": title]
    if includeDate {
      let reference = timestamp.timeIntervalSinceReferenceDate
      object["createdAt"] = reference
      object["updatedAt"] = reference
      object["trail"] = ["createdAt": reference]
    }
    if future { object["futureField"] = "keep-me" }
    return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  }

  static func collection(_ payloads: [Data]) -> Data {
    var data = Data("[".utf8)
    for (index, payload) in payloads.enumerated() {
      if index > 0 { data.append(0x2C) }
      data.append(payload)
    }
    data.append(0x5D)
    return data
  }

  static func entries(_ kind: RecordKind) -> [RecordJSONArray.Entry] {
    guard case .records(let entries) = RecordRowArchive.load(LocalStore.shared, kind: kind) else {
      preconditionFailure("Missing archive for \(kind)")
    }
    return entries
  }

  static func rowDocuments(_ kind: RecordKind) throws -> [String: Data] {
    var values: [String: Data] = [:]
    _ = try LocalStore.shared.scanDocuments(inKeyRange: kind.rowKeyRange) { key, data in values[key] = data }
    return values
  }

  static func ledger() throws -> [RecordLedgerRow] {
    guard let rows = LocalStore.shared.ledgerRows() else { preconditionFailure("Ledger unreadable") }
    return rows
  }

  static func migratesAllLegacyCollectionsAndWritesChangedRows() async throws {
    try resetAll()
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    var original: [RecordKind: Data] = [:]
    var ids: [RecordKind: [UUID]] = [:]
    for kind in kinds {
      let includeDate = kind != .person
      let first = UUID(), second = UUID()
      let payloads = [
        try payload(id: first, title: "\(kind.rawValue)-1", timestamp: timestamp, includeDate: includeDate),
        try payload(id: second, title: "\(kind.rawValue)-2", timestamp: timestamp, includeDate: includeDate)
      ]
      let data = collection(payloads)
      original[kind] = data
      ids[kind] = [first, second]
      try LocalStore.shared.write(kind.collectionKey, data: data)
    }
    RecordStore.stageRecordCollections(Set(kinds))
    await RecordStore.flushAsync()

    for kind in kinds {
      guard let originalData = original[kind] else { preconditionFailure() }
      guard case .data(let legacy) = LocalStore.shared.readOutcome(kind.legacyKey), legacy == originalData else {
        preconditionFailure("Legacy bytes were not preserved for \(kind)")
      }
      guard case .missing = LocalStore.shared.readOutcome(kind.collectionKey) else {
        preconditionFailure("Legacy collection key remained for \(kind)")
      }
      let loaded = entries(kind)
      let expectedPayloads = try RecordJSONArray.entries(in: originalData).map(\.payload)
      precondition(loaded.map(\.payload) == expectedPayloads, "Payload/order changed for \(kind)")
      precondition(String(decoding: loaded[0].payload, as: UTF8.self).contains("futureField"),
                   "Unknown field was lost for \(kind)")
      let expectedDate = kind == .person ? Date(timeIntervalSince1970: 0) : timestamp
      let rows = try ledger().filter { $0.kind == kind }
      precondition(rows.count == 2 && rows.allSatisfy { $0.updatedAt == expectedDate && $0.deletedAt == nil },
                   "Migration ledger timestamps wrong for \(kind)")
      guard case .data(let reconstructed) = RecordStore.load(kind.collectionKey) else {
        preconditionFailure("RecordStore.load did not reconstruct \(kind)")
      }
      let reconstructedEntries = try RecordJSONArray.entries(in: reconstructed)
      precondition(reconstructedEntries.map(\.id) == ids[kind])
    }

    // Only the edited row is written; order and other row bytes stay identical.
    let kind = RecordKind.task
    var current = entries(kind)
    let beforeRows = try rowDocuments(kind)
    let beforeManifest = try manifestData(kind)
    let beforeLedger = try ledger().filter { $0.kind == kind }
    var editedObject = try JSONSerialization.jsonObject(with: current[0].payload) as! [String: Any]
    editedObject["title"] = "edited task"
    current[0] = RecordJSONArray.Entry(id: current[0].id,
      payload: try JSONSerialization.data(withJSONObject: editedObject, options: [.sortedKeys]))
    let commitStarted = Date()
    try RecordStore.commitNow(writes: [(kind.collectionKey, collection(current.map(\.payload)))], removing: [])
    let afterRows = try rowDocuments(kind)
    let changedKeys = afterRows.keys.filter { beforeRows[$0] != afterRows[$0] }
    precondition(changedKeys == [kind.rowKey(current[0].id)], "Only the changed row must be written")
    let afterManifest = try manifestData(kind)
    precondition(afterManifest == beforeManifest, "Order-only manifest changed on an edit")
    let afterLedger = try ledger().filter { $0.kind == kind }
    let editedRow = afterLedger.first { $0.id == current[0].id }!
    let otherRow = afterLedger.first { $0.id == current[1].id }!
    precondition(editedRow.updatedAt >= commitStarted, "Edited row did not advance")
    precondition(otherRow.updatedAt == beforeLedger.first { $0.id == current[1].id }!.updatedAt,
                 "Unchanged row advanced")

    // Reorder writes only the manifest and never advances record timestamps.
    let reordered = Array(current.reversed())
    let beforeReorderRows = try rowDocuments(kind)
    let beforeReorderLedger = try ledger().filter { $0.kind == kind }
    try RecordStore.commitNow(writes: [(kind.collectionKey, collection(reordered.map(\.payload)))], removing: [])
    let afterReorderRows = try rowDocuments(kind)
    precondition(afterReorderRows == beforeReorderRows, "Reorder rewrote a record row")
    let manifest = try JSONDecoder().decode(RecordRowArchive.Manifest.self, from: try manifestData(kind))
    precondition(manifest.ids == reordered.map(\.id), "Reorder did not preserve the new order")
    let afterReorderLedger = try ledger().filter { $0.kind == kind }
    precondition(afterReorderLedger == beforeReorderLedger, "Reorder advanced the ledger")

    // Add and remove update only the affected rows and the manifest; the removed
    // record gets a permanent-deletion timestamp.
    let addedID = UUID()
    let added = RecordJSONArray.Entry(id: addedID,
      payload: try payload(id: addedID, title: "added", timestamp: Date()))
    let removedID = reordered[1].id
    let target = [reordered[0], added]
    try RecordStore.commitNow(writes: [(kind.collectionKey, collection(target.map(\.payload)))], removing: [])
    let finalRows = try rowDocuments(kind)
    precondition(finalRows[kind.rowKey(removedID)] == nil)
    precondition(finalRows[kind.rowKey(addedID)] != nil)
    let finalLedger = try ledger().filter { $0.kind == kind }
    precondition(finalLedger.first { $0.id == removedID }?.deletedAt != nil,
                 "Removed record did not get deletedAt")
    precondition(finalLedger.first { $0.id == addedID }?.deletedAt == nil,
                 "Added record has deletedAt")
    precondition(entries(kind).map(\.id) == [reordered[0].id, addedID])
  }

  static func multiKindCommitIsAtomic() throws {
    try resetAll()
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    let taskID = UUID(), folderID = UUID(), documentID = UUID()
    let task = try payload(id: taskID, title: "task", timestamp: timestamp)
    let folder = try payload(id: folderID, title: "folder", timestamp: timestamp)
    let document = try payload(id: documentID, title: "doc", timestamp: timestamp)
    try LocalStore.shared.write(RecordKind.task.collectionKey, data: collection([task]))
    try LocalStore.shared.write(RecordKind.folder.collectionKey, data: collection([folder]))
    try LocalStore.shared.write(RecordKind.document.collectionKey, data: collection([document]))

    // Fail on the document row; every collection, manifest, legacy copy and
    // ledger row must roll back together.
    try sql("""
      CREATE TRIGGER reject_document_row BEFORE INSERT ON documents
      WHEN NEW.key = '\(RecordKind.document.rowKey(documentID))'
      BEGIN SELECT RAISE(ABORT, 'fixture'); END;
      """)
    let changedTask = try payload(id: taskID, title: "task2", timestamp: timestamp)
    let changedFolder = try payload(id: folderID, title: "folder2", timestamp: timestamp)
    let changedDocument = try payload(id: documentID, title: "doc2", timestamp: timestamp)
    var failed = false
    do {
      try RecordStore.commitNow(writes: [
        (RecordKind.task.collectionKey, collection([changedTask])),
        (RecordKind.folder.collectionKey, collection([changedFolder])),
        (RecordKind.document.collectionKey, collection([changedDocument]))
      ], removing: [])
    } catch { failed = true }
    precondition(failed, "Rejected commit reported success")
    try sql("DROP TRIGGER reject_document_row;")
    for kind in [RecordKind.task, .folder, .document] {
      guard case .data = LocalStore.shared.readOutcome(kind.collectionKey) else {
        preconditionFailure("Legacy key lost after rollback for \(kind)")
      }
      guard case .missing = LocalStore.shared.readOutcome(kind.manifestKey) else {
        preconditionFailure("Manifest leaked after rollback for \(kind)")
      }
      let leakedRows = try rowDocuments(kind)
      precondition(leakedRows.isEmpty, "Rows leaked after rollback for \(kind)")
    }
    let leakedLedger = try ledger()
    precondition(leakedLedger.isEmpty, "Ledger leaked after rollback")

    // A ledger failure rolls back the record rows too.
    try sql("""
      CREATE TRIGGER reject_ledger BEFORE INSERT ON record_ledger
      BEGIN SELECT RAISE(ABORT, 'fixture'); END;
      """)
    failed = false
    do {
      try RecordStore.commitNow(writes: [
        (RecordKind.task.collectionKey, collection([changedTask]))
      ], removing: [])
    } catch { failed = true }
    precondition(failed, "Ledger failure reported success")
    try sql("DROP TRIGGER reject_ledger;")
    guard case .missing = LocalStore.shared.readOutcome(RecordKind.task.manifestKey) else {
      preconditionFailure("Record archive landed without its ledger")
    }
    guard case .data = LocalStore.shared.readOutcome(RecordKind.task.collectionKey) else {
      preconditionFailure("Legacy data lost after ledger failure")
    }

    // Retrying all three succeeds in one commit.
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, collection([changedTask])),
      (RecordKind.folder.collectionKey, collection([changedFolder])),
      (RecordKind.document.collectionKey, collection([changedDocument]))
    ], removing: [])
    for kind in [RecordKind.task, .folder, .document] {
      precondition(entries(kind).count == 1)
      guard case .missing = LocalStore.shared.readOutcome(kind.collectionKey) else {
        preconditionFailure("Legacy key remained after successful switch")
      }
    }
    let finalLedger = try ledger()
    precondition(finalLedger.count == 3)
  }

  static func migrationResumesAndKeepsUnreadableLegacy() async throws {
    try resetAll()
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    let taskID = UUID(), folderID = UUID()
    let taskData = collection([try payload(id: taskID, title: "task", timestamp: timestamp)])
    let folderData = collection([try payload(id: folderID, title: "folder", timestamp: timestamp)])
    let unreadable = Data("[{\"id\":\"broken\"".utf8)
    try LocalStore.shared.write(RecordKind.task.collectionKey, data: taskData)
    try LocalStore.shared.write(RecordKind.folder.collectionKey, data: folderData)
    try LocalStore.shared.write(RecordKind.source.collectionKey, data: unreadable)

    try sql("""
      CREATE TRIGGER reject_folder_manifest BEFORE INSERT ON documents
      WHEN NEW.key = '\(RecordKind.folder.manifestKey)'
      BEGIN SELECT RAISE(ABORT, 'fixture'); END;
      """)
    RecordStore.stageRecordCollections([.task, .folder, .source])
    await RecordStore.flushAsync()
    // The first kind migrated, the failed second kept its legacy document.
    guard case .records(let tasks) = RecordRowArchive.load(LocalStore.shared, kind: .task) else {
      preconditionFailure("First collection did not migrate")
    }
    precondition(tasks.map(\.id) == [taskID])
    guard case .missing = LocalStore.shared.readOutcome(RecordKind.folder.manifestKey) else {
      preconditionFailure("Failed collection left a manifest")
    }
    guard case .data(let folderLegacy) = LocalStore.shared.readOutcome(RecordKind.folder.collectionKey),
          folderLegacy == folderData else {
      preconditionFailure("Failed collection lost its legacy data")
    }
    guard case .data(let sourceLegacy) = LocalStore.shared.readOutcome(RecordKind.source.collectionKey),
          sourceLegacy == unreadable else {
      preconditionFailure("Unreadable legacy data was overwritten")
    }
    guard case .missing = LocalStore.shared.readOutcome(RecordKind.source.manifestKey) else {
      preconditionFailure("Unreadable legacy data was migrated as an empty archive")
    }
    try sql("DROP TRIGGER reject_folder_manifest;")

    RecordStore.stageRecordCollections([.task, .folder, .source])
    await RecordStore.flushAsync()
    guard case .records(let folders) = RecordRowArchive.load(LocalStore.shared, kind: .folder) else {
      preconditionFailure("Retry did not migrate the failed collection")
    }
    precondition(folders.map(\.id) == [folderID])
    guard case .data(let sourceAfter) = LocalStore.shared.readOutcome(RecordKind.source.collectionKey),
          sourceAfter == unreadable else {
      preconditionFailure("Unreadable legacy data changed during retry")
    }
    guard case .missing = LocalStore.shared.readOutcome(RecordKind.source.manifestKey) else {
      preconditionFailure("Unreadable legacy data became an archive")
    }
  }

  static func unreadableArchiveProtectsWrites() async throws {
    try resetAll()
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    let id = UUID()
    let data = collection([try payload(id: id, title: "task", timestamp: timestamp)])
    try LocalStore.shared.write(RecordKind.task.collectionKey, data: data)
    RecordStore.stageRecordCollections([.task])
    await RecordStore.flushAsync()
    try sql("UPDATE documents SET data = x'00' WHERE key = '\(RecordKind.task.rowKey(id))';")
    RecordArchiveTransaction.resetInMemoryState()
    guard case .invalid = RecordStore.loadRecordCollection(kind: .task) else {
      preconditionFailure("Damaged archive was served")
    }
    var failed = false
    do {
      try RecordStore.commitNow(writes: [(RecordKind.task.collectionKey, collection([]))], removing: [])
    } catch { failed = true }
    precondition(failed, "Write over an unreadable archive succeeded")
    guard case .data(let legacy) = LocalStore.shared.readOutcome(RecordKind.task.legacyKey),
          legacy == data else {
      preconditionFailure("Legacy copy changed after refused write")
    }
    guard case .failed = RecordStore.load(RecordKind.task.collectionKey) else {
      preconditionFailure("Unreadable archive was read as a collection")
    }
  }

  static func backupStyleRestoreWritesAllCollections() throws {
    try resetAll()
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    var writes: [(key: String, data: Data)] = []
    var expectedIDs: [RecordKind: UUID] = [:]
    for kind in kinds {
      let id = UUID()
      expectedIDs[kind] = id
      writes.append((kind.collectionKey, collection([try payload(id: id, title: "restored-\(kind.rawValue)", timestamp: timestamp)])))
    }
    try RecordStore.commitNow(writes: writes, removing: [])
    for kind in kinds {
      let loaded = entries(kind)
      precondition(loaded.map(\.id) == [expectedIDs[kind]!])
      guard case .missing = LocalStore.shared.readOutcome(kind.collectionKey) else {
        preconditionFailure("Restore left a collection document for \(kind)")
      }
      guard case .data = RecordStore.load(kind.collectionKey) else {
        preconditionFailure("Restored archive was not readable for \(kind)")
      }
      let row = try ledger().first { $0.kind == kind && $0.id == expectedIDs[kind]! }
      precondition(row != nil && row?.deletedAt == nil, "Restored record missing from ledger for \(kind)")
    }
  }

  static func legacyModelPayload(kind: RecordKind, id: UUID, index: Int, timestamp: Date) throws -> Data {
    let ref = timestamp.timeIntervalSinceReferenceDate
    var object: [String: Any] = ["id": id.uuidString]
    switch kind {
    case .task:
      object["title"] = "old-task-\(index)"
      object["isCompleted"] = false
      object["trail"] = ["createdAt": ref, "movedAt": ref]
    case .folder:
      object["name"] = "old-folder-\(index)"
      object["symbol"] = "folder"
      object["updatedAt"] = ref
    case .person:
      object["name"] = "old-person-\(index)"
    case .journal:
      object["createdAt"] = ref
      object["title"] = "old-journal-\(index)"
      object["summary"] = "old journal"
      object["source"] = "iphone"
    case .source:
      object["kind"] = "note"
      object["title"] = "old-source-\(index)"
      object["createdAt"] = ref
      object["updatedAt"] = ref
      object["processingStatus"] = "ready"
      object["privacy"] = [
        "classification": "unknown",
        "allowsCloudAI": false,
        "allowsAutomaticAgentAccess": false,
        "allowsAutomaticWebhook": false,
        "allowsTeamSharing": false,
        "updatedAt": ref
      ]
    case .document:
      object["title"] = "old-document-\(index)"
      object["kind"] = "document"
      object["markdown"] = "body"
      object["slides"] = []
      object["createdAt"] = ref
      object["updatedAt"] = ref
    case .folderChat:
      object["title"] = "old-chat-\(index)"
      object["createdAt"] = ref
      object["updatedAt"] = ref
      object["messages"] = []
    case .meeting:
      preconditionFailure("Meeting has its own archive")
    }
    return try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])
  }

  static func editedModelCollection(kind: RecordKind, legacyData: Data) throws -> (UUID, Data) {
    switch kind {
    case .task:
      var records = try JSONDecoder().decode([MemoraTask].self, from: legacyData)
      precondition(records[1].detail.isEmpty && records[1].relationships == TaskRelationships()
        && records[1].progress == .notStarted && !records[1].remindsAtDue)
      records[0].title = "edited-task"
      let encoded = try JSONEncoder().encode(records)
      let payloads = try RecordJSONArray.entries(in: encoded).map(\.payload)
      precondition(String(decoding: payloads[1], as: UTF8.self).contains("\"progress\""))
      return (records[0].id, encoded)
    case .folder:
      var records = try JSONDecoder().decode([MemoraSpace].self, from: legacyData)
      precondition(records[1].parentFolderID == nil && records[1].tone == nil)
      records[0].name = "edited-folder"
      return (records[0].id, try JSONEncoder().encode(records))
    case .person:
      var records = try JSONDecoder().decode([Person].self, from: legacyData)
      precondition(records[1].privacy.classification == .personal
        && records[1].privacy.updatedAt == Date(timeIntervalSince1970: 0))
      records[0].name = "edited-person"
      let encoded = try JSONEncoder().encode(records)
      let payloads = try RecordJSONArray.entries(in: encoded).map(\.payload)
      precondition(String(decoding: payloads[1], as: UTF8.self).contains("\"privacy\""))
      return (records[0].id, encoded)
    case .journal:
      var records = try JSONDecoder().decode([LifeLogEntry].self, from: legacyData)
      precondition(records[1].kind == .memo && records[1].origin == .manual
        && records[1].personIDs.isEmpty
        && records[1].privacy.updatedAt == Date(timeIntervalSince1970: 0))
      records[0].title = "edited-journal"
      let encoded = try JSONEncoder().encode(records)
      let payloads = try RecordJSONArray.entries(in: encoded).map(\.payload)
      precondition(String(decoding: payloads[1], as: UTF8.self).contains("\"personIDs\""))
      return (records[0].id, encoded)
    case .source:
      var records = try JSONDecoder().decode([ProjectSource].self, from: legacyData)
      precondition(records[1].summaryKnowledge == nil && records[1].revisions == nil)
      records[0].title = "edited-source"
      return (records[0].id, try JSONEncoder().encode(records))
    case .document:
      var records = try JSONDecoder().decode([MemoraDocument].self, from: legacyData)
      precondition(records[1].presentationPlan == nil && records[1].provenance == nil)
      records[0].title = "edited-document"
      return (records[0].id, try JSONEncoder().encode(records))
    case .folderChat:
      var records = try JSONDecoder().decode([ProjectChatThread].self, from: legacyData)
      precondition(records[1].pendingMessageID == nil && records[1].lastFailure == nil)
      records[0].title = "edited-chat"
      return (records[0].id, try JSONEncoder().encode(records))
    case .meeting:
      preconditionFailure("Meeting has its own archive")
    }
  }

  static func realModelEditsPreserveUnchangedLegacyRows() async throws {
    let timestamp = Date(timeIntervalSince1970: 1_650_000_000)
    for kind in kinds {
      try resetAll()
      let ids = (0..<5).map { _ in UUID() }
      let payloads = try ids.enumerated().map { index, id in
        try legacyModelPayload(kind: kind, id: id, index: index, timestamp: timestamp)
      }
      let legacy = collection(payloads)
      try LocalStore.shared.write(kind.collectionKey, data: legacy)
      RecordStore.stageRecordCollections([kind])
      await RecordStore.flushAsync()

      let migrated = entries(kind)
      precondition(migrated.map(\.id) == ids, "Migration order changed for \(kind)")
      precondition(migrated.map(\.payload) == payloads, "Migration rewrote legacy bytes for \(kind)")
      let expectedDate = kind == .person ? Date(timeIntervalSince1970: 0) : timestamp
      let beforeLedger = try ledger().filter { $0.kind == kind }
      precondition(beforeLedger.count == 5 && beforeLedger.allSatisfy {
        $0.updatedAt == expectedDate && $0.deletedAt == nil
      }, "Migration timestamps wrong for \(kind)")
      let beforeRows = try rowDocuments(kind)
      let beforeManifest = try manifestData(kind)

      let (editedID, encoded) = try editedModelCollection(kind: kind, legacyData: legacy)
      let commitStarted = Date()
      try RecordStore.commitNow(writes: [(kind.collectionKey, encoded)], removing: [])
      let afterRows = try rowDocuments(kind)
      precondition(afterRows.count == 5, "Row count changed for \(kind)")
      precondition(afterRows[kind.rowKey(editedID)] != beforeRows[kind.rowKey(editedID)],
                   "Edited row was not written for \(kind)")
      for id in ids.dropFirst() {
        let key = kind.rowKey(id)
        precondition(afterRows[key] == beforeRows[key],
                     "Unchanged legacy row bytes changed for \(kind)")
      }
      let afterManifest = try manifestData(kind)
      precondition(afterManifest == beforeManifest, "Edit changed manifest for \(kind)")
      let afterLedger = try ledger().filter { $0.kind == kind }
      let editedRow = afterLedger.first { $0.id == editedID }!
      precondition(editedRow.updatedAt >= commitStarted, "Edited row did not advance for \(kind)")
      for id in ids.dropFirst() {
        let old = beforeLedger.first { $0.id == id }!
        let new = afterLedger.first { $0.id == id }!
        precondition(new == old, "Unchanged legacy record advanced after one edit for \(kind)")
      }

      // Saving the same model-encoded collection again changes nothing.
      try RecordStore.commitNow(writes: [(kind.collectionKey, encoded)], removing: [])
      let repeatedRows = try rowDocuments(kind)
      let repeatedLedger = try ledger().filter { $0.kind == kind }
      precondition(repeatedRows == afterRows, "Unchanged save rewrote rows for \(kind)")
      precondition(repeatedLedger == afterLedger, "Unchanged save advanced ledger for \(kind)")
    }
  }

  static func duplicateLegacyIDsMigrateAndStayEditable() async throws {
    try resetAll()
    let old = Date(timeIntervalSince1970: 1_650_000_000)
    let duplicateID = UUID()
    let first = try legacyModelPayload(kind: .task, id: duplicateID, index: 0, timestamp: old)
    let identical = first
    let different = try legacyModelPayload(kind: .task, id: duplicateID, index: 1, timestamp: old)
    let legacy = collection([first, identical, different])
    try LocalStore.shared.write(RecordKind.task.collectionKey, data: legacy)

    RecordStore.stageRecordCollections([.task])
    await RecordStore.flushAsync()

    guard case .data(let legacyCopy) = LocalStore.shared.readOutcome(RecordKind.task.legacyKey),
          legacyCopy == legacy else {
      preconditionFailure("Duplicate-ID migration changed the legacy copy")
    }
    let migrated = entries(.task)
    precondition(migrated.count == 2, "Identical duplicate was not collapsed")
    precondition(migrated[0].id == duplicateID && migrated[0].payload == first)
    let assignedID = migrated[1].id
    precondition(assignedID != duplicateID)
    precondition(RecordJSONArray.id(in: migrated[1].payload) == assignedID,
                 "New duplicate ID was not written into its payload")
    var decoded = try JSONDecoder().decode([MemoraTask].self,
                                           from: RecordJSONArray.collectionData(migrated))
    precondition(decoded.map(\.title) == ["old-task-0", "old-task-1"])
    let rows = try ledger().filter { $0.kind == .task }
    precondition(rows.count == 2 && rows.allSatisfy { $0.updatedAt == old && $0.deletedAt == nil },
                 "Duplicate-ID migration ledger wrong")
    guard case .records(let manifestEntries) = RecordRowArchive.load(LocalStore.shared, kind: .task) else {
      preconditionFailure("Duplicate-ID archive unreadable")
    }
    precondition(manifestEntries.map(\.id) == [duplicateID, assignedID])

    // Both records are editable afterwards.
    decoded[0].title = "edited-first"
    let firstEditStarted = Date()
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, try JSONEncoder().encode(decoded))
    ], removing: [])
    let afterFirst = try ledger().filter { $0.kind == .task }
    precondition(afterFirst.first { $0.id == duplicateID }!.updatedAt >= firstEditStarted)
    precondition(afterFirst.first { $0.id == assignedID }!.updatedAt == old)
    decoded[1].title = "edited-second"
    let secondEditStarted = Date()
    try RecordStore.commitNow(writes: [
      (RecordKind.task.collectionKey, try JSONEncoder().encode(decoded))
    ], removing: [])
    let afterSecond = try ledger().filter { $0.kind == .task }
    precondition(afterSecond.first { $0.id == assignedID }!.updatedAt >= secondEditStarted)
    guard case .data(let storedData) = RecordStore.load(RecordKind.task.collectionKey) else {
      preconditionFailure("Edited duplicate archive was not readable")
    }
    let stored = try RecordJSONArray.entries(in: storedData)
    precondition(stored.count == 2)
    let storedTasks = try JSONDecoder().decode([MemoraTask].self,
                                               from: RecordJSONArray.collectionData(stored))
    precondition(storedTasks.map(\.title) == ["edited-first", "edited-second"])
  }

  static func unreadableLegacyMigrationReportsFailure() async throws {
    try resetAll()
    let unreadable = Data("[{\"id\":\"broken\"".utf8)
    try LocalStore.shared.write(RecordKind.source.collectionKey, data: unreadable)
    let failures = Mutex(0)
    RecordStore.stageRecordCollections([.source], onFailure: {
      failures.withLock { $0 += 1 }
    })
    await RecordStore.flushAsync()
    for _ in 0..<1000 where failures.withLock({ $0 }) == 0 {
      await Task.yield()
    }
    precondition(failures.withLock { $0 } == 1,
                 "Unreadable legacy migration was skipped without reporting failure")
    guard case .data(let kept) = LocalStore.shared.readOutcome(RecordKind.source.collectionKey),
          kept == unreadable else {
      preconditionFailure("Unreadable legacy bytes changed")
    }
    guard case .missing = LocalStore.shared.readOutcome(RecordKind.source.manifestKey) else {
      preconditionFailure("Unreadable legacy bytes were migrated")
    }
  }

  static func manifestData(_ kind: RecordKind) throws -> Data {
    guard case .data(let data) = LocalStore.shared.readOutcome(kind.manifestKey) else {
      preconditionFailure("Missing manifest for \(kind)")
    }
    return data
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
    precondition(status == SQLITE_OK, "SQLite fixture statement failed: \(statement)")
  }
}

enum MediaFiles {
  static func resolve(_ name: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { nil }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}
