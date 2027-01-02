import Foundation

/// One row of the change ledger. `updatedAt` is the last content change and
/// `deletedAt` is set only when a record is gone for good, never when it is
/// merely moved to the trash.
struct RecordLedgerRow: Equatable, Sendable {
  var kind: RecordKind
  var id: UUID
  var updatedAt: Date
  var deletedAt: Date?
}

struct RecordLedgerMutation: Equatable, Sendable {
  enum Mode: Equatable, Sendable {
    case upsert
    case insertIfAbsent
  }

  var row: RecordLedgerRow
  var mode: Mode = .upsert
}

struct RecordLedgerKey: Hashable, Sendable {
  var kind: RecordKind
  var id: UUID
}

/// Which clock a commit uses for records it inserts or changes. Ordinary edits
/// advance `updated_at` to the commit time; legacy imports and backup restores
/// keep the record's own timestamp, as the first migration does.
enum RecordLedgerTimestampPolicy: Sendable {
  case changeTime
  case recordTime
}

extension RecordLedgerRow {
  var key: RecordLedgerKey { RecordLedgerKey(kind: kind, id: id) }
}

extension LocalStore {
  /// Applies typed ledger mutations with record documents in one transaction.
  @discardableResult
  func applyBatch(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    expecting expected: [(key: String, data: Data?)] = [],
    recordLedger: [RecordLedgerMutation]
  ) throws -> Bool {
    let ledgerWrites = recordLedger.map { mutation -> LedgerWrite in
      LedgerWrite(
        kind: mutation.row.kind.rawValue,
        id: mutation.row.id.uuidString.lowercased(),
        updatedAt: mutation.row.updatedAt.timeIntervalSince1970,
        deletedAt: mutation.row.deletedAt?.timeIntervalSince1970,
        insertIfAbsent: mutation.mode == .insertIfAbsent
      )
    }
    return try applyBatch(writes: writes, removing: removals, expecting: expected, ledger: ledgerWrites)
  }

  /// The ledger as typed rows. Nil means the store could not answer.
  func ledgerRows() -> [RecordLedgerRow]? {
    guard let rows = readLedger() else { return nil }
    return rows.compactMap { row in
      guard let kind = RecordKind(rawValue: row.kind), let id = UUID(uuidString: row.id) else { return nil }
      return RecordLedgerRow(
        kind: kind,
        id: id,
        updatedAt: Date(timeIntervalSince1970: row.updatedAt),
        deletedAt: row.deletedAt.map { Date(timeIntervalSince1970: $0) }
      )
    }
  }
}
