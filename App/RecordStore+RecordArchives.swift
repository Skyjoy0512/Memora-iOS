import Foundation

/// The meeting side of one commit, expressed as ledger work for the shared
/// transaction coordinator. Meetings already have their typed archive diff in
/// `RecordStore+Meetings`; the coordinator only needs to know what changed.
struct RecordMeetingLedgerInput: Sendable {
  var initial: [(id: UUID, timestamp: Date)] = []
  var changed: [UUID] = []
  var removed: [UUID] = []
  var presentIDs: Set<UUID> = []
  var recordTime: [(id: UUID, timestamp: Date)] = []
}

struct RecordCollectionDiff: Sendable {
  var kind: RecordKind
  var oldEntries: [RecordJSONArray.Entry]
  var newEntries: [RecordJSONArray.Entry]
}

struct RecordArchivePreparation: Sendable {
  var writes: [(key: String, data: Data)]
  var removals: [String]
  var expecting: [(key: String, data: Data?)]
  var diffs: [RecordCollectionDiff]
  var initialEntries: [RecordKind: [RecordJSONArray.Entry]]
  var baseUpdates: [(RecordKind, [RecordJSONArray.Entry])]
}

/// Central place where the sync ledger is derived from saved documents. Screens
/// and operations never write ledger timestamps themselves: the diff between
/// what was stored and what is being committed decides what changed.
enum RecordArchiveTransaction {
  static let ledgerBackfillMarker = "memora.recordLedger.backfilled.v1"
  private static let trashKey = "memoraTrash"
  private static let lifeLogTrashKey = "memoraLifeLogTrash"
  nonisolated(unsafe) private static var archiveBases: [RecordKind: [RecordJSONArray.Entry]] = [:]
  nonisolated(unsafe) private static var archiveLoadFailed: Set<RecordKind> = []

  private struct TrashRecordIDs: Decodable {
    struct Ref: Decodable { var id: UUID }
    var meeting: Ref
    var tasks: [Ref]
    var lifeLogEntries: [Ref]
  }

  private struct TrashEntryIDs: Decodable {
    struct Ref: Decodable { var id: UUID }
    var entry: Ref
  }

  struct TrashMembership: Equatable {
    var keys: Set<RecordLedgerKey> = []
  }

  // MARK: - Ledger for a commit

  static func ledgerMutations(
    diffs: [RecordCollectionDiff],
    writes: [(key: String, data: Data)],
    removals: [String],
    meeting: RecordMeetingLedgerInput?,
    initialEntries: [RecordKind: [RecordJSONArray.Entry]],
    now: Date,
    timestampPolicy: RecordLedgerTimestampPolicy = .changeTime
  ) throws -> [RecordLedgerMutation] {
    let store = LocalStore.shared
    var newDocuments: [String: Data?] = [:]
    for (key, data) in writes { newDocuments[key] = data }
    for key in removals { newDocuments[key] = nil }

    let trashChanged = newDocuments[trashKey] != nil || newDocuments[lifeLogTrashKey] != nil
    let oldTrash: TrashMembership?
    let newTrash: TrashMembership?
    if trashChanged {
      let oldTrashData = readDocument(store, key: trashKey)
      let oldLifeTrashData = readDocument(store, key: lifeLogTrashKey)
      oldTrash = parseTrash(trashData: oldTrashData, lifeLogTrashData: oldLifeTrashData)
      let newTrashData = newDocuments[trashKey] ?? oldTrashData
      let newLifeTrashData = newDocuments[lifeLogTrashKey] ?? oldLifeTrashData
      newTrash = parseTrash(trashData: newTrashData, lifeLogTrashData: newLifeTrashData)
    } else {
      oldTrash = nil
      newTrash = nil
    }

    var presentIDs: [RecordKind: Set<UUID>] = [:]
    var mutations: [RecordLedgerKey: RecordLedgerMutation] = [:]

    func upsert(_ kind: RecordKind, _ id: UUID, at date: Date, mode: RecordLedgerMutation.Mode = .upsert) {
      let row = RecordLedgerRow(kind: kind, id: id, updatedAt: date, deletedAt: nil)
      mutations[row.key] = RecordLedgerMutation(row: row, mode: mode)
    }
    func markDeleted(_ kind: RecordKind, _ id: UUID) {
      let row = RecordLedgerRow(kind: kind, id: id, updatedAt: now, deletedAt: now)
      mutations[row.key] = RecordLedgerMutation(row: row, mode: .upsert)
    }
    func remove(_ kind: RecordKind, _ id: UUID) {
      let key = RecordLedgerKey(kind: kind, id: id)
      if newTrash?.keys.contains(key) == true { return }
      if presentIDs[kind]?.contains(id) == true { return }
      markDeleted(kind, id)
    }

    for (kind, entries) in initialEntries {
      for entry in entries {
        upsert(kind, entry.id, at: kind.migrationTimestamp(from: entry.payload), mode: .insertIfAbsent)
      }
    }

    for diff in diffs {
      let kind = diff.kind
      presentIDs[kind] = Set(diff.newEntries.map(\.id))
      let oldByID = Dictionary(diff.oldEntries.map { ($0.id, $0.payload) }, uniquingKeysWith: { first, _ in first })
      let newIDs = Set(diff.newEntries.map(\.id))
      for entry in diff.newEntries {
        if timestampPolicy == .recordTime {
          upsert(kind, entry.id, at: kind.migrationTimestamp(from: entry.payload))
          continue
        }
        if let oldPayload = oldByID[entry.id], kind.payloadsEquivalent(oldPayload, entry.payload) {
          continue
        }
        upsert(kind, entry.id, at: now)
      }
      for old in diff.oldEntries where !newIDs.contains(old.id) {
        remove(kind, old.id)
      }
    }

    if let meeting {
      presentIDs[.meeting] = meeting.presentIDs
      for item in meeting.initial {
        upsert(.meeting, item.id, at: item.timestamp, mode: .insertIfAbsent)
      }
      for item in meeting.recordTime {
        upsert(.meeting, item.id, at: item.timestamp)
      }
      for id in meeting.changed {
        upsert(.meeting, id, at: now)
      }
      for id in meeting.removed {
        remove(.meeting, id)
      }
    }

    if let oldTrash, let newTrash {
      let gone = oldTrash.keys.subtracting(newTrash.keys)
      for key in gone where presentIDs[key.kind]?.contains(key.id) != true {
        markDeleted(key.kind, key.id)
      }
    }

    return Array(mutations.values)
  }

  // MARK: - Per-record archives for the other collections

  static func prepareArchives(
    writes: [(key: String, data: Data)],
    removals: [String],
    expecting expected: [(key: String, data: Data?)]
  ) throws -> RecordArchivePreparation {
    let store = LocalStore.shared
    var managed: [RecordKind: Data] = [:]
    var managedKeys = Set<String>()
    for kind in RecordKind.allCases where kind != .meeting {
      managedKeys.insert(kind.collectionKey)
    }
    var preparedWrites: [(key: String, data: Data)] = []
    for write in writes {
      if let kind = RecordKind.allCases.first(where: { $0 != .meeting && $0.collectionKey == write.key }) {
        managed[kind] = write.data
      } else if !managedKeys.contains(write.key) {
        preparedWrites.append(write)
      }
    }

    var preparedRemovals = removals
    var preparedExpected = expected
    var diffs: [RecordCollectionDiff] = []
    var initialEntries: [RecordKind: [RecordJSONArray.Entry]] = [:]
    var baseUpdates: [(RecordKind, [RecordJSONArray.Entry])] = []

    for kind in RecordKind.allCases.sorted(by: { $0.rawValue < $1.rawValue }) where kind != .meeting {
      guard let newData = managed[kind] else { continue }
      guard !archiveLoadFailed.contains(kind) else { throw RecordRowArchive.Failure.unreadable }
      let newEntries = try RecordJSONArray.entries(in: newData)
      var previous: [RecordJSONArray.Entry]?
      var oldEntries: [RecordJSONArray.Entry] = []
      var source: Data?
      var archiveAbsent = false
      if let cached = archiveBases[kind] {
        previous = cached
        oldEntries = cached
      } else {
        switch RecordRowArchive.load(store, kind: kind) {
        case .records(let entries):
          archiveBases[kind] = entries
          previous = entries
          oldEntries = entries
        case .invalid:
          archiveLoadFailed.insert(kind)
          throw RecordRowArchive.Failure.unreadable
        case .absent:
          archiveAbsent = true
          switch store.readOutcome(kind.collectionKey) {
          case .data(let data):
            source = data
            oldEntries = try RecordJSONArray.entries(in: data)
          case .missing:
            oldEntries = []
          case .failed:
            throw LocalStore.StoreError.open(0)
          }
        }
      }

      let change: RecordRowArchive.Change
      if archiveAbsent {
        change = try RecordRowArchive.change(from: nil, to: newEntries, kind: kind, collection: source)
        preparedWrites.append((kind.manifestKey, try RecordRowArchive.manifestData(change.manifest)))
        if let source { preparedWrites.append((kind.legacyKey, source)) }
        preparedExpected.append((kind.collectionKey, source))
        preparedExpected.append((kind.manifestKey, nil))
        preparedExpected.append((kind.legacyKey, nil))
        preparedRemovals += change.removals
        initialEntries[kind] = newEntries
      } else {
        change = try RecordRowArchive.change(from: previous, to: newEntries, kind: kind, collection: nil)
        if change.manifestChanged {
          preparedWrites.append((kind.manifestKey, try RecordRowArchive.manifestData(change.manifest)))
        }
        preparedRemovals += change.removals
      }
      preparedWrites += change.documents
      diffs.append(RecordCollectionDiff(kind: kind, oldEntries: oldEntries, newEntries: newEntries))
      baseUpdates.append((kind, newEntries))
    }

    return RecordArchivePreparation(
      writes: preparedWrites, removals: preparedRemovals, expecting: preparedExpected,
      diffs: diffs, initialEntries: initialEntries, baseUpdates: baseUpdates
    )
  }

  static func apply(_ preparation: RecordArchivePreparation) {
    for (kind, entries) in preparation.baseUpdates {
      archiveBases[kind] = entries
      archiveLoadFailed.remove(kind)
    }
  }

  /// Test fixtures that clear the database in-process must also drop the
  /// in-memory diff bases so the next commit sees the new stored state.
  static func resetInMemoryState() {
    archiveBases.removeAll()
    archiveLoadFailed.removeAll()
  }

  static func loadRecordCollection(kind: RecordKind) -> RecordRowArchive.Load {
    RecordStore.queue.sync {
      let outcome = RecordRowArchive.load(LocalStore.shared, kind: kind)
      switch outcome {
      case .records(let entries):
        archiveBases[kind] = entries
        archiveLoadFailed.remove(kind)
      case .absent:
        archiveBases[kind] = nil
        archiveLoadFailed.remove(kind)
      case .invalid:
        archiveBases[kind] = nil
        archiveLoadFailed.insert(kind)
      }
      return outcome
    }
  }

  /// Moves the legacy collections into per-record archives, one collection per
  /// transaction. A failed or interrupted run leaves the legacy document in
  /// place, so the next launch retries only the collections still not migrated.
  static func stageRecordCollections(
    _ kinds: Set<RecordKind>,
    onFailure: (@MainActor () -> Void)? = nil,
    onComplete: (@MainActor () -> Void)? = nil
  ) {
    RecordStore.queue.async {
      var failed = false
      for kind in RecordKind.allCases where kind != .meeting && kinds.contains(kind) {
        do {
          try stageCollectionLocked(kind)
        } catch {
          failed = true
        }
      }
      if failed {
        if let onFailure { Task { @MainActor in onFailure() } }
      } else if let onComplete {
        Task { @MainActor in onComplete() }
      }
    }
  }

  private static func stageCollectionLocked(_ kind: RecordKind) throws {
    guard !archiveLoadFailed.contains(kind) else { throw RecordRowArchive.Failure.unreadable }
    let store = LocalStore.shared
    switch RecordRowArchive.load(store, kind: kind) {
    case .records(let entries):
      archiveBases[kind] = entries
      return
    case .invalid:
      archiveLoadFailed.insert(kind)
      throw RecordRowArchive.Failure.unreadable
    case .absent:
      break
    }
    let legacyData: Data
    switch store.readOutcome(kind.collectionKey) {
    case .missing:
      return
    case .failed:
      throw LocalStore.StoreError.open(0)
    case .data(let data):
      legacyData = data
    }
    let entries: [RecordJSONArray.Entry]
    do {
      entries = try RecordJSONArray.entries(in: legacyData)
    } catch {
      // Unreadable legacy bytes are left where they are; never migrate them as
      // an empty collection, and report the failure instead of skipping it.
      throw RecordRowArchive.Failure.unreadable
    }
    let change = try RecordRowArchive.change(from: nil, to: entries, kind: kind, collection: legacyData)
    var writes: [(key: String, data: Data)] = [
      (kind.manifestKey, try RecordRowArchive.manifestData(change.manifest)),
      (kind.legacyKey, legacyData)
    ]
    writes += change.documents
    let ledger = entries.map { entry in
      RecordLedgerMutation(
        row: RecordLedgerRow(kind: kind, id: entry.id,
                             updatedAt: kind.migrationTimestamp(from: entry.payload), deletedAt: nil),
        mode: .insertIfAbsent
      )
    }
    let landed = try store.applyBatch(
      writes: writes, removing: change.removals,
      expecting: [
        (kind.collectionKey, legacyData),
        (kind.manifestKey, nil),
        (kind.legacyKey, nil)
      ],
      recordLedger: ledger
    )
    guard landed else { throw RecordRowArchive.Failure.conflict }
    archiveBases[kind] = entries
    archiveLoadFailed.remove(kind)
  }

  private static func readDocument(_ store: LocalStore, key: String) -> Data? {
    switch store.readOutcome(key) {
    case .data(let data): data
    case .missing: nil
    case .failed: nil
    }
  }

  private static func trashMembership(
    in store: LocalStore,
    trashKey: String,
    lifeLogTrashKey: String
  ) throws -> TrashMembership? {
    let trash = readDocument(store, key: trashKey)
    let lifeTrash = readDocument(store, key: lifeLogTrashKey)
    return parseTrash(trashData: trash, lifeLogTrashData: lifeTrash)
  }

  private static func parseTrash(trashData: Data?, lifeLogTrashData: Data?) -> TrashMembership? {
    var membership = TrashMembership()
    if let trashData {
      guard let records = try? JSONDecoder().decode([TrashRecordIDs].self, from: trashData) else {
        return nil
      }
      for record in records {
        membership.keys.insert(RecordLedgerKey(kind: .meeting, id: record.meeting.id))
        for task in record.tasks {
          membership.keys.insert(RecordLedgerKey(kind: .task, id: task.id))
        }
        for entry in record.lifeLogEntries {
          membership.keys.insert(RecordLedgerKey(kind: .journal, id: entry.id))
        }
      }
    }
    if let lifeLogTrashData {
      guard let entries = try? JSONDecoder().decode([TrashEntryIDs].self, from: lifeLogTrashData) else {
        return nil
      }
      for entry in entries {
        membership.keys.insert(RecordLedgerKey(kind: .journal, id: entry.entry.id))
      }
    }
    return membership
  }

  // MARK: - Backfill for records saved before the ledger existed

  /// Adds ledger rows for records that were already stored, using each
  /// record's own update/creation date. The migration time is never written as
  /// a record's last change time. Runs once; a failure leaves the marker absent
  /// so the next launch retries.
  static func backfillLedgerIfNeeded(onFailure: (@MainActor () -> Void)? = nil) {
    RecordStore.queue.async {
      let store = LocalStore.shared
      switch store.readOutcome(ledgerBackfillMarker) {
      case .data: return
      case .failed:
        if let onFailure { Task { @MainActor in onFailure() } }
        return
      case .missing: break
      }

      var mutations: [RecordLedgerKey: RecordLedgerMutation] = [:]
      for kind in RecordKind.allCases {
        let entries: [RecordJSONArray.Entry]
        switch RecordRowArchive.load(store, kind: kind) {
        case .records(let loaded):
          entries = loaded
        case .invalid:
          if kind == .meeting {
            if let onFailure { Task { @MainActor in onFailure() } }
            return
          }
          continue
        case .absent:
          switch store.readOutcome(kind.collectionKey) {
          case .missing:
            continue
          case .failed:
            if let onFailure { Task { @MainActor in onFailure() } }
            return
          case .data(let data):
            do {
              entries = try RecordJSONArray.entries(in: data)
            } catch {
              if let onFailure { Task { @MainActor in onFailure() } }
              return
            }
          }
        }
        for entry in entries {
          let row = RecordLedgerRow(
            kind: kind,
            id: entry.id,
            updatedAt: kind.migrationTimestamp(from: entry.payload),
            deletedAt: nil
          )
          mutations[row.key] = RecordLedgerMutation(row: row, mode: .insertIfAbsent)
        }
      }

      do {
        _ = try store.applyBatch(
          writes: [(ledgerBackfillMarker, Data("1".utf8))],
          removing: [],
          expecting: [(ledgerBackfillMarker, nil)],
          recordLedger: Array(mutations.values)
        )
      } catch {
        if let onFailure { Task { @MainActor in onFailure() } }
      }
    }
  }
}

extension RecordStore {
  static func loadRecordCollection(kind: RecordKind) -> RecordRowArchive.Load {
    RecordArchiveTransaction.loadRecordCollection(kind: kind)
  }

  static func stageRecordCollections(
    _ kinds: Set<RecordKind>,
    onFailure: (@MainActor () -> Void)? = nil,
    onComplete: (@MainActor () -> Void)? = nil
  ) {
    RecordArchiveTransaction.stageRecordCollections(kinds, onFailure: onFailure, onComplete: onComplete)
  }
}
