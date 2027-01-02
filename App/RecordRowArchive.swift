import CryptoKit
import Foundation

/// The shared one-record-per-document archive used by the collections that
/// used to be stored as a single JSON array. It keeps the same row layout,
/// manifest and retired-legacy copy as `MeetingArchive`, so both formats share
/// the same on-disk contract.
struct RecordRowArchive {
  struct Config: Sendable {
    var kind: RecordKind
    var schemaVersion = 1
  }

  static let schemaVersion = 1
  private static let digestBytes = 32

  struct Manifest: Codable, Equatable, Sendable {
    var schemaVersion: Int
    var ids: [UUID]

    init(ids: [UUID], schemaVersion: Int = RecordRowArchive.schemaVersion) {
      self.schemaVersion = schemaVersion
      self.ids = ids
    }
  }

  struct Row: Equatable, Sendable {
    var id: UUID
    var document: Data
  }

  struct Change: Sendable {
    var manifest: Manifest
    var manifestChanged: Bool
    var documents: [(key: String, data: Data)]
    var removals: [String]
    var rebuild: [RecordJSONArray.Entry]?
    var rebuildSource: Data?
  }

  enum Failure: Error, Equatable {
    case duplicateID
    case unreadable
    case conflict
  }

  enum Load: Sendable {
    case absent
    case records([RecordJSONArray.Entry])
    case invalid
  }

  static func rowKey(_ id: UUID, kind: RecordKind) -> String {
    kind.rowKey(id)
  }

  static func isAbsent(_ store: LocalStore, kind: RecordKind) -> Bool {
    guard case .missing = store.readOutcome(kind.manifestKey) else { return false }
    do {
      var found = false
      _ = try store.scanDocuments(inKeyRange: kind.rowKeyRange) { _, _ in
        found = true
        throw Failure.conflict
      }
      if found { return false }
    } catch {
      return false
    }
    guard case .missing = store.readOutcome(kind.legacyKey) else { return false }
    return true
  }

  static func load(_ store: LocalStore, kind: RecordKind) -> Load {
    let manifestData: Data
    switch store.readOutcome(kind.manifestKey) {
    case .missing:
      return isAbsent(store, kind: kind) ? .absent : .invalid
    case .failed: return .invalid
    case .data(let data): manifestData = data
    }
    guard let manifest = try? JSONDecoder().decode(Manifest.self, from: manifestData),
          manifest.schemaVersion == schemaVersion,
          manifest.ids.count <= 100_000 else { return .invalid }
    var positions: [UUID: Int] = [:]
    positions.reserveCapacity(manifest.ids.count)
    for (index, id) in manifest.ids.enumerated() {
      guard positions.updateValue(index, forKey: id) == nil else { return .invalid }
    }

    var entries = [RecordJSONArray.Entry?](repeating: nil, count: manifest.ids.count)
    var scanned = 0
    do {
      scanned = try store.scanDocuments(inKeyRange: kind.rowKeyRange) { key, document in
        guard key.count == kind.rowPrefix.count + 36,
              let id = UUID(uuidString: String(key.dropFirst(kind.rowPrefix.count))),
              key == kind.rowKey(id),
              let position = positions[id],
              entries[position] == nil,
              let payload = verifiedPayload(document, expecting: id) else {
          throw Failure.unreadable
        }
        entries[position] = RecordJSONArray.Entry(id: id, payload: payload)
      }
    } catch {
      return .invalid
    }
    guard scanned == manifest.ids.count else { return .invalid }
    let loaded = entries.compactMap { $0 }
    guard loaded.count == manifest.ids.count else { return .invalid }
    return .records(loaded)
  }

  static func verifiedPayload(_ document: Data, expecting id: UUID) -> Data? {
    guard document.count > digestBytes else { return nil }
    let digest = document.prefix(digestBytes)
    let payload = document.dropFirst(digestBytes)
    guard Data(SHA256.hash(data: payload)) == digest,
          RecordJSONArray.id(in: Data(payload)) == id else { return nil }
    return Data(payload)
  }

  private static func uniqueIDs(_ records: [RecordJSONArray.Entry]) throws -> Set<UUID> {
    var ids = Set<UUID>()
    ids.reserveCapacity(records.count)
    for record in records {
      guard ids.insert(record.id).inserted else { throw Failure.duplicateID }
    }
    return ids
  }

  static func change(
    from previous: [RecordJSONArray.Entry]?,
    to records: [RecordJSONArray.Entry],
    kind: RecordKind,
    collection: Data?
  ) throws -> Change {
    let encoder = JSONEncoder()
    guard let previous else {
      _ = try uniqueIDs(records)
      let rows = rebuiltRows(records, legacy: collection, kind: kind)
      return Change(manifest: Manifest(ids: records.map(\.id)), manifestChanged: true,
                    documents: rows.map { (kind.rowKey($0.id), $0.document) },
                    removals: [kind.collectionKey],
                    rebuild: records, rebuildSource: collection)
    }
    if previous.count == records.count,
       previous.elementsEqual(records, by: { $0.id == $1.id }) {
      _ = try uniqueIDs(records)
      var documents: [(key: String, data: Data)] = []
      for (record, stored) in zip(records, previous)
      where !kind.payloadsEquivalent(record.payload, stored.payload) {
        documents.append((kind.rowKey(record.id), try row(record, encoder: encoder)))
      }
      return Change(manifest: Manifest(ids: []), manifestChanged: false, documents: documents,
                    removals: [], rebuild: nil, rebuildSource: nil)
    }
    let present = try uniqueIDs(records)
    let manifest = Manifest(ids: records.map(\.id))
    var positions: [UUID: Int] = [:]
    positions.reserveCapacity(previous.count)
    for (index, record) in previous.enumerated() { positions[record.id] = index }
    var documents: [(key: String, data: Data)] = []
    for record in records {
      guard let position = positions[record.id] else {
        documents.append((kind.rowKey(record.id), try row(record, encoder: encoder)))
        continue
      }
      if !kind.payloadsEquivalent(previous[position].payload, record.payload) {
        documents.append((kind.rowKey(record.id), try row(record, encoder: encoder)))
      }
    }
    let removed = previous.map(\.id).filter { !present.contains($0) }.map { kind.rowKey($0) }
    let orderChanged = manifest.ids != previous.map(\.id)
    return Change(manifest: manifest, manifestChanged: orderChanged, documents: documents,
                  removals: removed, rebuild: nil, rebuildSource: nil)
  }

  static func staleRemovals(for change: Change, kind: RecordKind, in store: LocalStore) -> [String] {
    guard change.rebuild != nil else { return change.removals }
    let written = Set(change.documents.map(\.key))
    var stale: [String] = []
    _ = try? store.scanDocuments(inKeyRange: kind.rowKeyRange) { key, _ in
      if !written.contains(key) { stale.append(key) }
    }
    return stale + change.removals
  }

  static func rebuiltRows(_ records: [RecordJSONArray.Entry], legacy: Data?, kind: RecordKind) -> [Row] {
    if let legacy, let slices = try? RecordJSONArray.objectRanges(in: legacy), slices.count == records.count {
      var rows: [Row] = []
      rows.reserveCapacity(slices.count)
      for (index, range) in slices.enumerated() {
        let payload = legacy.subdata(in: range)
        guard RecordJSONArray.id(in: payload) == records[index].id else {
          return encodedRows(records)
        }
        let chosen = kind.payloadsEquivalent(payload, records[index].payload)
          ? payload : records[index].payload
        rows.append(Row(id: records[index].id, document: document(chosen)))
      }
      return rows
    }
    return encodedRows(records)
  }

  private static func encodedRows(_ records: [RecordJSONArray.Entry]) -> [Row] {
    records.map { Row(id: $0.id, document: document($0.payload)) }
  }

  private static func row(_ record: RecordJSONArray.Entry, encoder: JSONEncoder) throws -> Data {
    document(record.payload)
  }

  static func document(_ payload: Data) -> Data {
    var document = Data(capacity: digestBytes + payload.count)
    document.append(Data(SHA256.hash(data: payload)))
    document.append(payload)
    return document
  }

  static func manifestData(_ manifest: Manifest) throws -> Data {
    try JSONEncoder().encode(manifest)
  }
}
