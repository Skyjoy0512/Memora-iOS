import CryptoKit
import Darwin
import Foundation
import SQLite3

/// Checks the record row archive against the real store: the switch from the
/// collection document, one-record writes, order changes, damage, rollback,
/// cancellation before writer admission and the cost of each at 100 to 50,000
/// records.
@main
enum MeetingArchiveChecks {
  private static let mediaNames = ["play.m4a", "part.m4a", "note.jpg"]

  static func main() async throws {
    try mediaNames.forEach { name in
      try Data(name.utf8).write(to: MediaFiles.root.appendingPathComponent(name))
    }
    switch CommandLine.arguments[2] {
    case "contract":
      try migratesAndRetiresCollection()
      try rebuildsEditedCandidateOnFirstCommit()
      try writesOnlyChangedRows()
      try replacesIDAtEqualCount()
      try appliesInsertionsRemovalsAndOrder()
      try addsAndRemovesMultipleIDs()
      try recordsSimultaneousReorderAndEdit()
      try rejectsDuplicateIDs()
      try rejectsDamagedRowsWithoutFallingBack()
      try rejectsMismatchedRows()
      try distinguishesAbsenceFromMissingManifest()
      try writesThePreparedPayload()
      try rollsBackOnFailedWrite()
      try settlesCompanionDraftsSynchronously()
      try await cancelsBatchBeforeWriterAdmission()
      try await serializesAsyncSnapshotsInSubmissionOrder()
      try recoversKnownGoodRowsFromDamagedArchive()
      try rejectsUnrecoverableManifests()
      try await recoversThroughStoreWrapperWithoutClearingLatch()
      print("Meeting archive: migration, first-commit edit, single-row writes, equal-count replacement, "
        + "multi-id changes, reorder/edit, duplicates, damaged rows, absence, rollback, "
        + "cancellation before admission, main-actor snapshot ordering, partial recovery "
        + "and retry passed.")
    default:
      guard let count = Int(CommandLine.arguments[2]), (100...50_000).contains(count) else {
        preconditionFailure("Unexpected synthetic count")
      }
      try scale(count)
    }
  }

  // MARK: - Contract

  private static func migratesAndRetiresCollection() throws {
    let store = try open("archive-switch")
    let rows = try fixtureRows(count: 4)
    let original = collection(rows)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    guard case .absent = MeetingArchive.load(store) else {
      preconditionFailure("A store without rows must report the collection as the authority")
    }

    let records = try JSONDecoder().decode([Meeting].self, from: original)
    try commit(store, from: nil, to: records)
    precondition(data(store, MeetingRowStaging.collectionKey) == nil)
    precondition(data(store, MeetingArchive.legacyKey) == original)
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("Rows written by the switch were not readable")
    }
    precondition(loaded == records)
    guard let firstRow = rowDocument(store, id: records[0].id) else {
      preconditionFailure("First row is missing")
    }
    precondition(String(decoding: firstRow.dropFirst(32), as: UTF8.self).contains("futureField"),
                 "An untouched record must keep the bytes it was stored with")
    let keysAfterSwitch = try rowKeys(store)
    precondition(keysAfterSwitch.count == records.count)
  }

  /// A first save that carries an edit must not let the legacy bytes win on the
  /// next read. Untouched records keep their exact legacy slice, unknown fields
  /// included, while the edited record is stored from the candidate and the
  /// retired collection keeps the original snapshot.
  private static func rebuildsEditedCandidateOnFirstCommit() throws {
    let name = "archive-rebuild-edit"
    let store = try open(name)
    let rows = try fixtureRows(count: 4)
    let original = collection(rows)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    var edited = try JSONDecoder().decode([Meeting].self, from: original)
    edited[1].title = "最初の保存で直した題名"
    edited[1].summary = "最初の保存で直した本文"

    let slices = try MeetingRowStaging.objectRanges(in: original)
    precondition(slices.count == edited.count)
    var untouched: [String: Data] = [:]
    for (index, range) in slices.enumerated() where index != 1 {
      let payload = original.subdata(in: range)
      var document = Data(SHA256.hash(data: payload))
      document.append(payload)
      untouched[MeetingArchive.rowKey(edited[index].id)] = document
    }

    try commit(store, from: nil, to: edited)
    precondition(data(store, MeetingRowStaging.collectionKey) == nil,
                 "The collection document must be retired by the first commit")
    precondition(data(store, MeetingArchive.legacyKey) == original,
                 "The retired collection must be the original snapshot")

    let reopened = try open(name)
    precondition(data(reopened, MeetingRowStaging.collectionKey) == nil,
                 "The reopened archive still holds the collection document")
    precondition(data(reopened, MeetingArchive.legacyKey) == original,
                 "The reopened archive lost the original snapshot")
    guard case .records(let loaded) = MeetingArchive.load(reopened) else {
      preconditionFailure("The first commit's rebuilt rows were not readable")
    }
    precondition(loaded == edited)
    precondition(loaded[1].title == "最初の保存で直した題名")
    precondition(loaded[1].summary == "最初の保存で直した本文")

    let documents = try rowDocuments(reopened)
    precondition(documents.count == edited.count)
    for (key, document) in untouched {
      precondition(documents[key] == document,
                   "An unaffected first-commit row was not the original digest-plus-JSON bytes")
    }
    let firstPayload = documents[MeetingArchive.rowKey(edited[0].id)]!.dropFirst(32)
    precondition(String(decoding: firstPayload, as: UTF8.self).contains("futureField"),
                 "An untouched first-commit row lost its unknown field")

    guard let editedDocument = documents[MeetingArchive.rowKey(edited[1].id)] else {
      preconditionFailure("The edited row is missing")
    }
    let editedPayload = editedDocument.dropFirst(32)
    let candidate = try JSONDecoder().decode(Meeting.self, from: editedPayload)
    precondition(candidate == edited[1],
                 "The first commit kept the legacy fields for an edited record")
    precondition(Data(editedPayload) != original.subdata(in: slices[1]),
                 "The edited row reused the legacy payload")
    let editedText = String(decoding: editedPayload, as: UTF8.self)
    precondition(editedText.contains("最初の保存で直した題名"))
    precondition(!editedText.contains("記録1"), "The edited row kept the legacy fields")
  }

  private static func writesOnlyChangedRows() throws {
    let store = try open("archive-edit")
    let records = try seeded(store, count: 12, name: "archive-edit")
    var edited = records
    edited[5].title = "編集した記録"
    edited[5].summary = "編集した本文"
    let before = try rowDocuments(store)
    let change = try MeetingArchive.change(from: records, to: edited, collection: nil)
    precondition(change.documents.count == 1 && change.removals.isEmpty)
    precondition(!change.manifestChanged)
    try commit(store, change: change)
    let after = try rowDocuments(store)
    let changed = before.filter { after[$0.key] != $0.value }
    precondition(changed.count == 1 && changed.first?.key == MeetingArchive.rowKey(records[5].id))
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("Edited rows were not readable")
    }
    precondition(loaded == edited)
  }

  /// Replacing one id while the count stays the same must remove the row that
  /// left. Leaving it behind makes the manifest and the stored rows disagree,
  /// so the archive no longer reopens.
  private static func replacesIDAtEqualCount() throws {
    let store = try open("archive-equal-count")
    let records = try seeded(store, count: 3, name: "archive-equal-count")
    let before = try rowDocuments(store)
    let replacement = madeMeeting("置き換えた記録")
    let target = [records[0], records[1], replacement]
    let change = try MeetingArchive.change(from: records, to: target, collection: nil)
    precondition(change.manifestChanged)
    precondition(change.removals == [MeetingArchive.rowKey(records[2].id)])
    try commit(store, change: change)

    let after = try rowDocuments(store)
    precondition(after.count == target.count)
    precondition(after[MeetingArchive.rowKey(records[2].id)] == nil)
    precondition(after[MeetingArchive.rowKey(replacement.id)] != nil)
    precondition(after[MeetingArchive.rowKey(records[0].id)] == before[MeetingArchive.rowKey(records[0].id)])
    precondition(after[MeetingArchive.rowKey(records[1].id)] == before[MeetingArchive.rowKey(records[1].id)])
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("An equal-count id replacement was not readable")
    }
    precondition(loaded == target)
  }

  private static func appliesInsertionsRemovalsAndOrder() throws {
    let store = try open("archive-order")
    let records = try seeded(store, count: 8, name: "archive-order")
    let added = Meeting(id: UUID(), title: "追加した記録", createdAt: .now, duration: 0,
                        source: .recording, status: .ready, summary: "", keyPoints: [], decisions: [],
                        openQuestions: [], transcript: [], spaceID: nil)
    let reordered = [added] + records.reversed().dropFirst(2)
    let change = try MeetingArchive.change(from: records, to: reordered, collection: nil)
    precondition(change.manifestChanged)
    precondition(change.removals.count == 2)
    try commit(store, change: change)
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("Reordered rows were not readable")
    }
    precondition(loaded == reordered)
    let keysAfterReorder = try rowKeys(store)
    precondition(keysAfterReorder.count == reordered.count)
  }

  /// One save can add and remove several ids at once; every id that is gone
  /// from the new list is removed, in the previous order.
  private static func addsAndRemovesMultipleIDs() throws {
    let store = try open("archive-multi-id")
    let records = try seeded(store, count: 6, name: "archive-multi-id")
    let first = madeMeeting("追加A")
    let second = madeMeeting("追加B")
    let target = [first, records[2], second, records[4]]
    let change = try MeetingArchive.change(from: records, to: target, collection: nil)
    precondition(change.manifestChanged)
    let removedIDs = [records[0].id, records[1].id, records[3].id, records[5].id]
    precondition(change.removals == removedIDs.map(MeetingArchive.rowKey))
    precondition(Set(change.documents.map(\.key)) ==
      Set([first.id, second.id].map(MeetingArchive.rowKey)))
    try commit(store, change: change)
    let keys = try rowKeys(store)
    precondition(keys.count == target.count)
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("A multi-id change was not readable")
    }
    precondition(loaded == target)
  }

  /// A reorder and an edit in one change keeps the untouched rows' bytes, writes
  /// only the edited row and stores the new manifest order.
  private static func recordsSimultaneousReorderAndEdit() throws {
    let store = try open("archive-reorder-edit")
    let records = try seeded(store, count: 4, name: "archive-reorder-edit")
    var target = Array(records.reversed())
    target[1].title = "並べ替えと編集"
    let before = try rowDocuments(store)
    let change = try MeetingArchive.change(from: records, to: target, collection: nil)
    precondition(change.manifestChanged)
    precondition(change.removals.isEmpty)
    precondition(change.documents.count == 1)
    precondition(change.documents.first?.key == MeetingArchive.rowKey(target[1].id))
    try commit(store, change: change)

    let after = try rowDocuments(store)
    for record in records where record.id != target[1].id {
      let key = MeetingArchive.rowKey(record.id)
      precondition(after[key] == before[key], "An unchanged row was rewritten")
    }
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("A reorder/edit was not readable")
    }
    precondition(loaded == target)
    guard let manifestData = data(store, MeetingArchive.manifestKey) else {
      preconditionFailure("Missing manifest")
    }
    let manifest = try JSONDecoder().decode(MeetingArchive.Manifest.self, from: manifestData)
    precondition(manifest.ids == target.map(\.id))
  }

  /// A duplicate id is refused before anything is encoded or written, for a
  /// proposed list, for a same-order edit and for a rebuild with no previous set.
  private static func rejectsDuplicateIDs() throws {
    let store = try open("archive-duplicates")
    let records = try seeded(store, count: 3, name: "archive-duplicates")
    let before = try rowDocuments(store)

    do {
      _ = try MeetingArchive.change(from: records, to: [records[0], records[0], records[2]],
                                    collection: nil)
      preconditionFailure("A proposed list with a duplicate id was accepted")
    } catch MeetingArchive.Failure.duplicateID {}

    // Same order and count, so this reaches the pure-edit fast path.
    let duplicatePrevious = [records[0], records[0], records[1]]
    var duplicateEdit = duplicatePrevious
    duplicateEdit[1].title = "重複した記録"
    do {
      _ = try MeetingArchive.change(from: duplicatePrevious, to: duplicateEdit, collection: nil)
      preconditionFailure("A same-order edit with a duplicate id was accepted")
    } catch MeetingArchive.Failure.duplicateID {}

    do {
      _ = try MeetingArchive.change(from: nil, to: [records[0], records[0]], collection: nil)
      preconditionFailure("A rebuild with a duplicate id was accepted")
    } catch MeetingArchive.Failure.duplicateID {}

    let after = try rowDocuments(store)
    precondition(after == before, "A refused duplicate list changed the rows")
  }

  private static func rejectsDamagedRowsWithoutFallingBack() throws {
    let store = try open("archive-damage")
    let records = try seeded(store, count: 3, name: "archive-damage")
    try sql("archive-damage", """
      UPDATE documents SET data = x'00' WHERE key = '\(MeetingArchive.rowKey(records[1].id))';
      """)
    guard case .invalid = MeetingArchive.load(store) else {
      preconditionFailure("A damaged row must not be served")
    }
    try sql("archive-damage", "DELETE FROM documents WHERE key = '\(MeetingArchive.manifestKey)';")
    guard case .invalid = MeetingArchive.load(store) else {
      preconditionFailure("A missing manifest beside a retired copy is damage, not absence")
    }
    precondition(data(store, MeetingArchive.legacyKey) != nil,
                 "The previous collection must survive a damaged archive")
  }

  /// A row whose payload names a different record, a manifest that lists a row
  /// that is not there, and an extra row are all refused rather than served.
  private static func rejectsMismatchedRows() throws {
    for damage in ["foreign", "missing", "extra"] {
      let store = try open("archive-\(damage)")
      let records = try seeded(store, count: 4, name: "archive-\(damage)")
      let database = "archive-\(damage)"
      switch damage {
      case "foreign":
        // Row 1 now carries record 0's payload, digest and all.
        let donor = data(store, MeetingArchive.rowKey(records[0].id))!
        try sql(database, "UPDATE documents SET data = X'\(donor.map { String(format: "%02x", $0) }.joined())' "
          + "WHERE key = '\(MeetingArchive.rowKey(records[1].id))';")
      case "missing":
        try sql(database, "DELETE FROM documents WHERE key = '\(MeetingArchive.rowKey(records[2].id))';")
      default:
        try sql(database, "INSERT OR REPLACE INTO documents (key, data, updated_at) VALUES "
          + "('\(MeetingArchive.rowKey(UUID()))', X'00', 0);")
      }
      guard case .invalid = MeetingArchive.load(store) else {
        preconditionFailure("A \(damage) row set was served")
      }
      // The rows are refused, not repaired; the collection is not used in place
      // of a detected damaged archive.
      let rows = try rowKeys(store)
      precondition(damage == "extra" ? rows.count == 5 : rows.count == (damage == "missing" ? 3 : 4))
    }
  }

  /// A missing manifest is only the first-run state when the archive left no
  /// other trace. Live rows or a retired copy mean the archive existed, so it
  /// must be protected instead of rebuilt from the original collection.
  private static func distinguishesAbsenceFromMissingManifest() throws {
    let absent = try open("archive-truly-absent")
    guard case .absent = MeetingArchive.load(absent) else {
      preconditionFailure("An empty store must report the original collection as the authority")
    }

    let live = try open("archive-missing-manifest")
    let records = try seeded(live, count: 3, name: "archive-missing-manifest")
    let liveRows = try rowKeys(live)
    precondition(liveRows.count == records.count)
    // Remove the retired copy too, so only the live rows prove the archive
    // existed. The scan aborts at the first row.
    try sql("archive-missing-manifest", """
      DELETE FROM documents
      WHERE key = '\(MeetingArchive.manifestKey)' OR key = '\(MeetingArchive.legacyKey)';
      """)
    let remainingRows = try rowKeys(live)
    precondition(remainingRows.count == records.count)
    guard case .invalid = MeetingArchive.load(live) else {
      preconditionFailure("A missing manifest beside live rows must be damage")
    }

    let retired = try open("archive-retired-empty")
    let emptyCollection = collection([])
    try retired.write(MeetingRowStaging.collectionKey, data: emptyCollection)
    try commit(retired, from: nil, to: [])
    precondition(data(retired, MeetingArchive.legacyKey) == emptyCollection)
    try sql("archive-retired-empty",
            "DELETE FROM documents WHERE key = '\(MeetingArchive.manifestKey)';")
    let retiredRows = try rowKeys(retired)
    precondition(retiredRows.isEmpty)
    guard case .invalid = MeetingArchive.load(retired) else {
      preconditionFailure("A missing manifest beside a retired empty collection must be damage")
    }
  }

  /// An edit hands the save the record it already encoded off the main actor.
  /// The archive writes those bytes rather than encoding the record again.
  private static func writesThePreparedPayload() throws {
    let store = try open("archive-prepared")
    let records = try seeded(store, count: 3, name: "archive-prepared")
    var edited = records
    edited[1].title = "準備済みの題名"
    let encoder = JSONEncoder()
    let payload = try encoder.encode(edited[1])
    let change = try MeetingArchive.change(from: records, to: edited, collection: nil,
                                           prepared: [edited[1].id: payload])
    precondition(change.documents.count == 1)
    let document = change.documents[0].data
    precondition(Data(document.dropFirst(32)) == payload,
                 "The prepared bytes were not the ones written")
    try commit(store, change: change)
    guard case .records(let loaded) = MeetingArchive.load(store) else {
      preconditionFailure("The prepared row was not readable")
    }
    precondition(loaded == edited)
  }

  private static func rollsBackOnFailedWrite() throws {
    let store = try open("archive-rollback")
    let rows = try fixtureRows(count: 3)
    let original = collection(rows)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    let records = try JSONDecoder().decode([Meeting].self, from: original)
    try sql("archive-rollback", """
      CREATE TRIGGER reject_manifest BEFORE INSERT ON documents
      WHEN NEW.key = '\(MeetingArchive.manifestKey)'
      BEGIN SELECT RAISE(ABORT, 'synthetic disk failure'); END;
      """)
    do {
      try commit(store, from: nil, to: records)
      preconditionFailure("A failed write was accepted")
    } catch is LocalStore.StoreError {}
    precondition(data(store, MeetingRowStaging.collectionKey) == original)
    precondition(data(store, MeetingArchive.manifestKey) == nil)
    let keysAfterFailure = try rowKeys(store)
    precondition(keysAfterFailure.isEmpty)
  }

  /// A synchronous meeting commit owns only the drafts named by its writes and
  /// removals. It settles those after the transaction lands, leaves an
  /// unrelated pending draft alone, and keeps the draft when the transaction
  /// fails. Every step stays on the main actor without a suspension, so a
  /// queued save cannot settle itself in the middle of the check.
  private static func settlesCompanionDraftsSynchronously() throws {
    try MainActor.assumeIsolated {
      try LocalStore.shared.prepare()
      let records = [madeMeeting("同期保存の記録")]
      // Seed the previous records so this transaction writes the new row and
      // manifest instead of rebuilding the archive from a collection document.
      RecordStore.seedMeetingBase([])

      let replacementKey = uniqueKey("replacement")
      let removalKey = uniqueKey("removal")
      let replacementDraft = Data("draft replacement".utf8)
      let removalDraft = Data("draft removal".utf8)
      let replacement = Data("transaction replacement".utf8)

      RecordStore.saveData(replacementDraft, key: replacementKey)
      RecordStore.saveData(removalDraft, key: removalKey)
      try RecordStore.commitNow(writes: [(replacementKey, replacement)], removing: [removalKey],
                                meetings: records)

      precondition(RecordStore.dataWriteRevisions(for: [replacementKey, removalKey]).isEmpty,
                   "A successful synchronous commit left its companion drafts pending")
      precondition(latestData(replacementKey) == replacement,
                   "The replaced draft was not settled to the transaction's bytes")
      precondition(singletonData(replacementKey) == replacement,
                   "The replacement did not reach the temporary SQLite singleton")
      precondition(latestData(removalKey) == nil,
                   "The removed draft was still readable through loadLatestData")
      precondition(singletonData(removalKey) == nil,
                   "The removed draft was still stored in the temporary SQLite singleton")

      let unrelatedKey = uniqueKey("unrelated")
      let unrelatedDraft = Data("draft unrelated".utf8)
      RecordStore.saveData(unrelatedDraft, key: unrelatedKey)
      let otherKey = uniqueKey("other")
      try RecordStore.commitNow(writes: [(otherKey, Data("other document".utf8))], removing: [],
                                meetings: records)
      precondition(RecordStore.dataWriteRevisions(for: [unrelatedKey]).count == 1,
                   "A key outside the transaction was settled")
      precondition(latestData(unrelatedKey) == unrelatedDraft,
                   "An unrelated pending draft was replaced by its store value")

      let failedKey = uniqueKey("failed")
      let failedDraft = Data("draft failed".utf8)
      RecordStore.saveData(failedDraft, key: failedKey)
      RecordStore.setFailureInjection(true)
      defer { RecordStore.setFailureInjection(false) }
      do {
        try RecordStore.commitNow(writes: [(failedKey, Data("failed replacement".utf8))],
                                  removing: [], meetings: records)
        preconditionFailure("An injected failed meeting batch was accepted")
      } catch is LocalStore.StoreError {}
      precondition(RecordStore.dataWriteRevisions(for: [failedKey]).count == 1,
                   "A failed meeting batch settled its companion draft")
      precondition(latestData(failedKey) == failedDraft,
                   "A failed meeting batch did not keep the pending draft readable")
      precondition(singletonData(failedKey) == failedDraft,
                   "The pending draft and the temporary SQLite singleton disagreed after failure")
    }
  }

  /// A batch cancelled before the writer queue takes ownership must not write
  /// the record or the journal, and must leave the draft where recovery will
  /// find it next launch. Retrying the same input then lands both documents and
  /// settles the draft in one transaction.
  @MainActor
  private static func cancelsBatchBeforeWriterAdmission() async throws {
    try LocalStore.shared.prepare()
    let existing = RecordStore.storedMeetings() ?? []
    RecordStore.seedMeetingBase(existing)

    let id = UUID()
    let record = Meeting(id: id, title: "取り消した復旧", createdAt: .now, duration: 0,
                         source: .recording, status: .ready, summary: "", keyPoints: [],
                         decisions: [], openQuestions: [], transcript: [], spaceID: nil)
    let target = existing + [record]
    let suffix = UUID().uuidString
    let journalKey = "fixture.cancel.journal.\(suffix)"
    let draftKey = "fixture.cancel.draft.\(suffix)"
    let journal = Data("cancelled recovery journal".utf8)
    let draft = Data("interrupted recording draft".utf8)
    try RecordStore.saveDataNow(draft, key: draftKey)

    let cancelled = Task { @MainActor in
      try await RecordStore.commitAsync(writes: [(journalKey, journal)], removing: [draftKey],
                                        meetings: target)
    }
    cancelled.cancel()
    do {
      try await cancelled.value
      preconditionFailure("A batch cancelled before admission was accepted")
    } catch is CancellationError {
      // Expected: the writer queue never took ownership.
    }
    precondition(singletonData(journalKey) == nil,
                 "A cancelled batch wrote its journal document")
    precondition(singletonData(draftKey) == draft,
                 "A cancelled batch removed the recording draft")
    precondition(singletonData(MeetingArchive.rowKey(id)) == nil,
                 "A cancelled batch wrote its record row")
    precondition((RecordStore.storedMeetings()?.contains { $0.id == id }) != true,
                 "A cancelled batch made the record visible")

    try await RecordStore.commitAsync(writes: [(journalKey, journal)], removing: [draftKey],
                                      meetings: target)
    precondition(singletonData(journalKey) == journal,
                 "A clean retry did not write the journal document")
    precondition(singletonData(draftKey) == nil,
                 "A clean retry did not remove the recording draft")
    precondition(singletonData(MeetingArchive.rowKey(id)) != nil,
                 "A clean retry did not write the record row")
    precondition((RecordStore.storedMeetings()?.contains { $0.id == id }) == true,
                 "The retried record was not readable from the archive")
  }

  /// The main actor must hand an earlier recording snapshot to the serial
  /// writer before a newer save is requested. The writer is held by a queue
  /// semaphore (not by blocking the main actor). The submission signal fires in
  /// the same main-actor turn as the earlier commit; with the admission kept on
  /// that actor, the enqueue is synchronous there, so this test's newer request
  /// is guaranteed to land behind it. Without the fix the earlier admission can
  /// resume on another executor, so whether this fixture catches the inversion
  /// depends on scheduling rather than a timing guarantee.
  @MainActor
  private static func serializesAsyncSnapshotsInSubmissionOrder() async throws {
    try LocalStore.shared.prepare()
    guard let base = RecordStore.storedMeetings() else {
      preconditionFailure("The shared archive was not readable before the ordering check")
    }
    RecordStore.seedMeetingBase(base)

    let id = UUID()
    let createdAt = Date(timeIntervalSince1970: 1_700_000_000)
    func record(_ title: String) -> Meeting {
      Meeting(id: id, title: title, createdAt: createdAt, duration: 0, source: .recording,
              status: .ready, summary: "", keyPoints: [], decisions: [], openQuestions: [],
              transcript: [], spaceID: nil)
    }
    let older = base + [record("先に送った録音の題名")]
    let newer = base + [record("後に保存した題名")]

    // Holding the serial writer must not occupy the main actor: the earlier
    // task still needs to reach its enqueue, and the newer save still needs to
    // be requested behind it.
    let writerGate = DispatchSemaphore(value: 0)
    RecordStore.queue.async { writerGate.wait() }
    defer { writerGate.signal() }

    let submitted = MainActorSubmissionSignal()
    let earlier = Task { @MainActor in
      // With admission on the main actor, the signal and the commit share one
      // turn: the earlier task continues into commitAsync and enqueues its
      // writer block before yielding the actor.
      submitted.signal()
      try await RecordStore.commitAsync(writes: [], removing: [], meetings: older)
    }
    await submitted.wait()

    RecordStore.saveMeetings(newer)
    writerGate.signal()
    try await earlier.value
    await RecordStore.flushAsync()

    // A separate connection reads what committed, not the writer's in-memory
    // diff base.
    let reopened = LocalStore(
      fileURL: MediaFiles.root.appendingPathComponent("memora-check-shared.sqlite"))
    try reopened.prepare()
    guard case .records(let stored) = MeetingArchive.load(reopened) else {
      preconditionFailure("The reopened ordering fixture was not readable")
    }
    precondition(stored == newer,
                 "A newer save was overwritten by the earlier recording snapshot")
  }

  /// A partially damaged archive recovers exactly the rows whose canonical key,
  /// digest, payload and embedded id still agree with an explicit manifest id.
  /// The manifest order is not key order, and the damaged, foreign, missing and
  /// unlisted rows are skipped. Raw snapshots prove the read wrote nothing and
  /// the complete archive stays invalid.
  private static func recoversKnownGoodRowsFromDamagedArchive() throws {
    let name = "archive-recover"
    let store = try open(name)
    let fixture = try fixtureRows(count: 6)
    let original = collection(fixture)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    let records = try JSONDecoder().decode([Meeting].self, from: original)
    try commit(store, from: nil, to: records)

    // Manifest order deliberately differs from the key order of the rows.
    let order = [records[5], records[2], records[1], records[4], records[0], records[3]].map(\.id)
    try store.write(MeetingArchive.manifestKey,
                    data: try MeetingArchive.manifestData(MeetingArchive.Manifest(ids: order)))

    // Row 0's digest cannot match its payload.
    try sql(name, "UPDATE documents SET data = x'00' "
      + "WHERE key = '\(MeetingArchive.rowKey(records[0].id))';")
    // Row 1 becomes a byte-for-byte copy of row 4: the digest is valid, but the
    // payload names record 4 instead of record 1.
    let donor = data(store, MeetingArchive.rowKey(records[4].id))!
    try sql(name, "UPDATE documents SET data = X'\(donor.map { String(format: "%02x", $0) }.joined())' "
      + "WHERE key = '\(MeetingArchive.rowKey(records[1].id))';")
    // Row 2 is gone, while an unlisted record is still valid and present.
    try sql(name, "DELETE FROM documents WHERE key = '\(MeetingArchive.rowKey(records[2].id))';")
    let unlisted = madeMeeting("一覧にない記録")
    let unlistedPayload = try JSONEncoder().encode(unlisted)
    var unlistedDocument = Data(SHA256.hash(data: unlistedPayload))
    unlistedDocument.append(unlistedPayload)
    try store.write(MeetingArchive.rowKey(unlisted.id), data: unlistedDocument)

    guard data(store, MeetingArchive.legacyKey) != nil else {
      preconditionFailure("The fixture must keep the retired snapshot")
    }
    let manifestBefore = data(store, MeetingArchive.manifestKey)
    let rowsBefore = try rowDocuments(store)
    let legacyBefore = data(store, MeetingArchive.legacyKey)
    guard case .invalid = MeetingArchive.load(store) else {
      preconditionFailure("The damaged archive was served as a complete one")
    }

    let recovered = try MeetingArchive.recoverableRecords(in: store)
    precondition(recovered == [records[5], records[4], records[3]],
                 "Recovery did not return the manifest-ordered known-good rows")

    let rowsAfter = try rowDocuments(store)
    precondition(data(store, MeetingArchive.manifestKey) == manifestBefore,
                 "Recovery rewrote the manifest")
    precondition(rowsAfter == rowsBefore, "Recovery rewrote the rows")
    precondition(data(store, MeetingArchive.legacyKey) == legacyBefore,
                 "Recovery touched the retired snapshot")
    guard case .invalid = MeetingArchive.load(store) else {
      preconditionFailure("Recovery made the complete archive readable")
    }
  }

  /// Recovery still requires one unambiguous, readable manifest: a missing,
  /// corrupt or duplicate-id manifest is refused even though live rows and the
  /// retired snapshot are present, and the refusal writes nothing.
  private static func rejectsUnrecoverableManifests() throws {
    let fixture = try fixtureRows(count: 3)
    let original = collection(fixture)
    let records = try JSONDecoder().decode([Meeting].self, from: original)

    for damage in ["missing", "corrupt", "empty", "duplicate"] {
      let name = "archive-recover-manifest-\(damage)"
      let store = try open(name)
      try store.write(MeetingRowStaging.collectionKey, data: original)
      try commit(store, from: nil, to: records)
      switch damage {
      case "missing":
        try sql(name, "DELETE FROM documents WHERE key = '\(MeetingArchive.manifestKey)';")
      case "corrupt":
        try sql(name, "UPDATE documents SET data = x'00' "
          + "WHERE key = '\(MeetingArchive.manifestKey)';")
      case "empty":
        try store.write(MeetingArchive.manifestKey, data: Data())
      default:
        try store.write(MeetingArchive.manifestKey, data: try MeetingArchive.manifestData(
          MeetingArchive.Manifest(ids: [records[0].id, records[0].id, records[1].id])))
      }

      let rowsBefore = try rowDocuments(store)
      let legacyBefore = data(store, MeetingArchive.legacyKey)
      precondition(rowsBefore.count == records.count && legacyBefore != nil,
                   "The \(damage) fixture must still hold rows and the retired snapshot")
      do {
        _ = try MeetingArchive.recoverableRecords(in: store)
        preconditionFailure("An \(damage) manifest was accepted")
      } catch MeetingArchive.Failure.unreadable {}
      let rowsAfter = try rowDocuments(store)
      precondition(rowsAfter == rowsBefore,
                   "A refused \(damage) manifest changed the rows")
      precondition(data(store, MeetingArchive.legacyKey) == legacyBefore,
                   "A refused \(damage) manifest changed the retired snapshot")
    }
  }

  /// The store wrapper runs recovery on the persistence queue. Reading the
  /// damaged shared archive leaves its rows alone, returns the known-good rows
  /// in manifest order and does not clear the write protection latch that the
  /// failed load set.
  @MainActor
  private static func recoversThroughStoreWrapperWithoutClearingLatch() async throws {
    try LocalStore.shared.prepare()
    let base = RecordStore.storedMeetings() ?? []
    RecordStore.seedMeetingBase(base)

    let suffix = UUID().uuidString
    func made(_ title: String) -> Meeting {
      Meeting(id: UUID(), title: "\(title) \(suffix)", createdAt: .now, duration: 0,
              source: .recording, status: .ready, summary: "", keyPoints: [], decisions: [],
              openQuestions: [], transcript: [], spaceID: nil)
    }
    let good = [made("復旧できるA"), made("復旧できるB")]
    let damaged = made("壊れた記録")
    let target = base + good + [damaged]
    try RecordStore.commitNow(writes: [], removing: [], meetings: target)
    RecordStore.seedMeetingBase(target)

    try LocalStore.shared.write(MeetingArchive.rowKey(damaged.id), data: Data([0]))
    guard case .invalid = RecordStore.loadMeetings() else {
      preconditionFailure("The damaged shared archive was served")
    }
    let manifestBefore = singletonData(MeetingArchive.manifestKey)

    let recovered = try await RecordStore.recoverableMeetingArchive()
    precondition(recovered.map(\.id) == (base + good).map(\.id),
                 "The store wrapper did not return the manifest-ordered good rows")
    precondition(singletonData(MeetingArchive.rowKey(damaged.id)) == Data([0]),
                 "Recovery repaired the damaged row")
    precondition(singletonData(MeetingArchive.manifestKey) == manifestBefore,
                 "Recovery rewrote the shared manifest")

    do {
      try RecordStore.saveMeetingsNow(target)
      preconditionFailure("Recovery cleared the write protection latch")
    } catch MeetingArchive.Failure.unreadable {}

    let cancelled = Task { @MainActor in
      try await RecordStore.recoverableMeetingArchive()
    }
    cancelled.cancel()
    do {
      _ = try await cancelled.value
      preconditionFailure("A cancelled recovery published its records")
    } catch is CancellationError {}
  }

  private static func uniqueKey(_ label: String) -> String {
    "fixture.sync-draft.\(label).\(UUID().uuidString)"
  }

  @MainActor
  private static func latestData(_ key: String) -> Data? {
    switch RecordStore.loadLatestData(key) {
    case .data(let data): return data
    case .absent: return nil
    case .failed: preconditionFailure("The temporary SQLite store could not be read")
    }
  }

  @MainActor
  private static func singletonData(_ key: String) -> Data? {
    switch LocalStore.shared.readOutcome(key) {
    case .data(let data): return data
    case .missing: return nil
    case .failed: preconditionFailure("The temporary SQLite singleton could not be read")
    }
  }

  // MARK: - Scale

  private static func scale(_ count: Int) throws {
    let name = "archive-scale-\(count)"
    let store = try open(name)
    let rows = try fixtureRows(count: count)
    let original = collection(rows)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    let records = try JSONDecoder().decode([Meeting].self, from: original)

    // The way the app stored records before: encode the whole collection and
    // rewrite it.
    var legacyEncode: [Double] = []
    var legacyWrite: [Double] = []
    for _ in 0..<3 {
      let encodeStart = ContinuousClock.now
      let encoded = try JSONEncoder().encode(records)
      let encodedAt = ContinuousClock.now
      try store.write(MeetingRowStaging.collectionKey, data: encoded)
      let writtenAt = ContinuousClock.now
      legacyEncode.append(milliseconds(encodeStart, encodedAt))
      legacyWrite.append(milliseconds(encodedAt, writtenAt))
    }
    try store.write(MeetingRowStaging.collectionKey, data: original)

    let switchStart = ContinuousClock.now
    try commit(store, from: nil, to: records)
    let switchEnd = ContinuousClock.now

    var editTimes: [Double] = []
    var current = records
    for trial in 0..<9 {
      let index = (trial * 7 + 3) % current.count
      let previous = current
      current[index].title = "編集\(trial)"
      let start = ContinuousClock.now
      let edit = try MeetingArchive.change(from: previous, to: current, collection: nil)
      try commit(store, change: edit)
      let end = ContinuousClock.now
      editTimes.append(milliseconds(start, end))
      precondition(edit.documents.count == 1)
    }

    var manifestTimes: [Double] = []
    var scanTimes: [Double] = []
    for _ in 0..<3 {
      guard let manifestData = data(store, MeetingArchive.manifestKey) else {
        preconditionFailure("Missing manifest")
      }
      let start = ContinuousClock.now
      let manifest = try JSONDecoder().decode(MeetingArchive.Manifest.self, from: manifestData)
      let decodedAt = ContinuousClock.now
      var seen = 0
      _ = try store.scanDocuments(inKeyRange: MeetingArchive.keyRange) { _, _ in seen += 1 }
      let scannedAt = ContinuousClock.now
      manifestTimes.append(milliseconds(start, decodedAt))
      scanTimes.append(milliseconds(decodedAt, scannedAt))
      precondition(manifest.ids.count == count && seen == count)
    }

    var archiveRead: [Double] = []
    for _ in 0..<3 {
      let start = ContinuousClock.now
      let loaded: [Meeting]
      switch MeetingArchive.load(store) {
      case .records(let records): loaded = records
      default: preconditionFailure("Archive became unreadable")
      }
      let end = ContinuousClock.now
      precondition(loaded == current)
      archiveRead.append(milliseconds(start, end))
    }

    var blobRead: [Double] = []
    var blobDecode: [Double] = []
    for _ in 0..<3 {
      let start = ContinuousClock.now
      guard let bytes = data(store, MeetingArchive.legacyKey) else { preconditionFailure("Missing copy") }
      let readAt = ContinuousClock.now
      let decoded = try JSONDecoder().decode([Meeting].self, from: bytes)
      let end = ContinuousClock.now
      precondition(decoded.count == count)
      blobRead.append(milliseconds(start, readAt))
      blobDecode.append(milliseconds(readAt, end))
    }

    let metrics: [String: Any] = [
      "records": count,
      "collectionBytes": original.count,
      "legacyEncodeMS": median(legacyEncode),
      "legacyWriteMS": median(legacyWrite),
      "switchMS": milliseconds(switchStart, switchEnd),
      "singleEditMS": median(editTimes),
      "archiveLoadMS": median(archiveRead),
      "blobReadMS": median(blobRead),
      "blobDecodeMS": median(blobDecode),
      "manifestDecodeMS": median(manifestTimes),
      "rowScanMS": median(scanTimes),
    ]
    print(String(decoding: try JSONSerialization.data(withJSONObject: metrics, options: .sortedKeys), as: UTF8.self))
  }

  // MARK: - Helpers

  private static func seeded(_ store: LocalStore, count: Int, name: String) throws -> [Meeting] {
    let rows = try fixtureRows(count: count)
    let original = collection(rows)
    try store.write(MeetingRowStaging.collectionKey, data: original)
    let records = try JSONDecoder().decode([Meeting].self, from: original)
    try commit(store, from: nil, to: records)
    return records
  }

  private static func madeMeeting(_ title: String) -> Meeting {
    Meeting(id: UUID(), title: title, createdAt: .now, duration: 0, source: .recording,
            status: .ready, summary: "", keyPoints: [], decisions: [], openQuestions: [],
            transcript: [], spaceID: nil)
  }

  /// The same sequence the app's store performs for a record save.
  private static func commit(_ store: LocalStore, from previous: [Meeting]?, to meetings: [Meeting]) throws {
    let source: Data? = data(store, MeetingRowStaging.collectionKey)
    var change = try MeetingArchive.change(from: previous, to: meetings, collection: source)
    change.removals = MeetingArchive.staleRemovals(for: change, in: store)
    try commit(store, change: change, source: source)
  }

  private static func commit(_ store: LocalStore, change: MeetingArchive.Change,
                             source: Data? = nil) throws {
    var documents = change.documents
    if change.manifestChanged || change.rebuild != nil {
      documents.append((key: MeetingArchive.manifestKey,
                        data: try MeetingArchive.manifestData(change.manifest)))
    }
    if let source { documents.append((key: MeetingArchive.legacyKey, data: source)) }
    let landed = try store.applyBatch(
      writes: documents, removing: change.removals,
      expecting: change.rebuild != nil ? [(MeetingRowStaging.collectionKey, source)] : [])
    precondition(landed)
  }

  private static func rowKeys(_ store: LocalStore) throws -> [String] {
    var keys: [String] = []
    _ = try store.scanDocuments(inKeyRange: MeetingArchive.keyRange) { key, _ in keys.append(key) }
    return keys
  }

  private static func rowDocuments(_ store: LocalStore) throws -> [String: Data] {
    var values: [String: Data] = [:]
    _ = try store.scanDocuments(inKeyRange: MeetingArchive.keyRange) { key, data in values[key] = data }
    return values
  }

  private static func rowDocument(_ store: LocalStore, id: UUID) -> Data? {
    data(store, MeetingArchive.rowKey(id))
  }

  private static func fixtureRows(count: Int) throws -> [Data] {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
    let now = Date(timeIntervalSince1970: 1_700_000_000)
    return try (0..<count).map { ordinal in
      let id = UUID(uuidString: String(format: "23000000-0000-4000-8000-%012d", ordinal + 1))!
      var record = Meeting(id: id, title: "記録\(ordinal) { \"引用\" } \\ パス",
        createdAt: now, duration: 27, source: .importFile, status: .ready,
        summary: "本文・空白\n改行と日付", keyPoints: ["確認"], decisions: [], openQuestions: [],
        transcript: [], privacy: RecordPrivacy(updatedAt: now))
      if ordinal == 0 {
        record.rawAudioReference = "play.m4a"
        record.originalAudioFileNames = ["part.m4a"]
        record.photoFileNames = ["note.jpg"]
      }
      let encoded = try encoder.encode(record)
      if ordinal != 0 { return encoded }
      let futureField = Data(#"{"futureField":{"value":"brackets } [ and \"quote\"","list":[1,2]},"#.utf8)
      return futureField + encoded.dropFirst()
    }
  }

  private static func collection(_ rows: [Data]) -> Data {
    var result = Data(" [ \n".utf8)
    for (index, row) in rows.enumerated() {
      if index > 0 { result.append(contentsOf: ",\n".utf8) }
      result.append(row)
    }
    result.append(contentsOf: "\n ] \n".utf8)
    return result
  }

  private static func open(_ name: String) throws -> LocalStore {
    let store = LocalStore(fileURL: MediaFiles.root.appendingPathComponent("\(name).sqlite"))
    try store.prepare()
    return store
  }

  private static func data(_ store: LocalStore, _ key: String) -> Data? {
    switch store.readOutcome(key) {
    case .data(let value): value
    case .missing: nil
    case .failed: preconditionFailure("Could not read fixture")
    }
  }

  private static func sql(_ name: String, _ statement: String) throws {
    var db: OpaquePointer?
    let url = MediaFiles.root.appendingPathComponent("\(name).sqlite")
    precondition(sqlite3_open_v2(url.path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK)
    defer { sqlite3_close(db) }
    precondition(sqlite3_exec(db, statement, nil, nil, nil) == SQLITE_OK)
  }

  private static func median(_ values: [Double]) -> Double {
    precondition(!values.isEmpty)
    return values.sorted()[values.count / 2]
  }

  private static func milliseconds(_ start: ContinuousClock.Instant, _ end: ContinuousClock.Instant) -> Double {
    let time = start.duration(to: end).components
    return Double(time.seconds) * 1_000 + Double(time.attoseconds) / 1e15
  }
}

/// Lets a main-actor task report that it has reached the submission point.
/// The resumed waiter cannot run until the submitting task yields the actor.
/// With admission kept on that actor, the yield follows the synchronous writer
/// enqueue; otherwise that boundary depends on where the old admission resumes.
@MainActor
private final class MainActorSubmissionSignal {
  private var received = false
  private var waiters: [CheckedContinuation<Void, Never>] = []

  func signal() {
    received = true
    let pending = waiters
    waiters.removeAll()
    for waiter in pending { waiter.resume() }
  }

  func wait() async {
    guard !received else { return }
    await withCheckedContinuation { waiters.append($0) }
  }
}

/// The production stores read this one key from `MemoraModel`; the check
/// compiles this minimal fixture instead of the whole model so the real
/// `RecordStore` transaction code runs unchanged.
enum MemoraModel {
  enum StorageKey {
    static let meetings = "memoraMeetings"
  }
}

enum MediaFiles {
  static let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)

  static func resolve(_ name: String) -> URL? {
    guard ["play.m4a", "part.m4a", "note.jpg"].contains(name) else { return nil }
    let url = root.appendingPathComponent(name)
    return FileManager.default.fileExists(atPath: url.path) ? url : nil
  }

  static func reference(for url: URL) -> String? { resolve(url.lastPathComponent) == url ? url.lastPathComponent : nil }
  static func writePhoto(_ data: Data) -> String? { preconditionFailure("Decoding should leave the fixture files alone") }
  static func deletePhoto(_ name: String) { preconditionFailure("Decoding should leave the fixture files alone") }
}
