import Foundation

/// The meeting side of one commit, expressed as ledger work for the shared
/// transaction coordinator. Meetings already have their typed archive diff in
/// `RecordStore+Meetings`; the coordinator only needs to know what changed.
struct RecordMeetingLedgerInput: Sendable {
  var initial: [(id: UUID, timestamp: Date)] = []
  var changed: [UUID] = []
  var removed: [UUID] = []
  var presentIDs: Set<UUID> = []
}

/// Central place where the sync ledger is derived from saved documents. Screens
/// and operations never write ledger timestamps themselves: the diff between
/// what was stored and what is being committed decides what changed.
enum RecordArchiveTransaction {
  static let ledgerBackfillMarker = "memora.recordLedger.backfilled.v1"
  private static let trashKey = "memoraTrash"
  private static let lifeLogTrashKey = "memoraLifeLogTrash"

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
    writes: [(key: String, data: Data)],
    removals: [String],
    meeting: RecordMeetingLedgerInput?,
    now: Date
  ) throws -> [RecordLedgerMutation] {
    let store = LocalStore.shared
    var newDocuments: [String: Data?] = [:]
    for (key, data) in writes { newDocuments[key] = data }
    for key in removals { newDocuments[key] = nil }

    let trashChanged = newDocuments[trashKey] != nil || newDocuments[lifeLogTrashKey] != nil
    let oldTrash = try trashChanged ? trashMembership(in: store, trashKey: trashKey, lifeLogTrashKey: lifeLogTrashKey) : nil
    let newTrash: TrashMembership?
    if trashChanged {
      let oldTrashData = readDocument(store, key: trashKey)
      let oldLifeTrashData = readDocument(store, key: lifeLogTrashKey)
      let newTrashData = newDocuments[trashKey] ?? oldTrashData
      let newLifeTrashData = newDocuments[lifeLogTrashKey] ?? oldLifeTrashData
      newTrash = parseTrash(trashData: newTrashData, lifeLogTrashData: newLifeTrashData)
    } else {
      newTrash = oldTrash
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

    for kind in RecordKind.allCases where kind != .meeting {
      let collectionKey = kind.collectionKey
      guard let newValue = newDocuments[collectionKey] else { continue }
      let oldData = readDocument(store, key: collectionKey)
      let oldEntries: [RecordJSONArray.Entry]
      if let oldData {
        guard let parsed = try? RecordJSONArray.entries(in: oldData) else { continue }
        oldEntries = parsed
      } else {
        oldEntries = []
      }
      let newEntries: [RecordJSONArray.Entry]
      if let newData = newValue {
        guard let parsed = try? RecordJSONArray.entries(in: newData) else { continue }
        newEntries = parsed
      } else {
        newEntries = []
      }
      presentIDs[kind] = Set(newEntries.map(\.id))
      let oldByID = Dictionary(oldEntries.map { ($0.id, $0.payload) }, uniquingKeysWith: { first, _ in first })
      let newIDs = Set(newEntries.map(\.id))
      for entry in newEntries {
        if let oldPayload = oldByID[entry.id], RecordJSONArray.equivalent(oldPayload, entry.payload) {
          continue
        }
        upsert(kind, entry.id, at: now)
      }
      for old in oldEntries where !newIDs.contains(old.id) {
        remove(kind, old.id)
      }
    }

    if let meeting {
      presentIDs[.meeting] = meeting.presentIDs
      for item in meeting.initial {
        upsert(.meeting, item.id, at: item.timestamp, mode: .insertIfAbsent)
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
            guard let parsed = try? RecordJSONArray.entries(in: data) else { continue }
            entries = parsed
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
