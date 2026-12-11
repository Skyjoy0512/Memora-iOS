import Foundation

/// Row-per-record storage for everything the Intelligence Layer derives. One
/// item, event, evidence or job is one document, so a save writes only what
/// changed and a damaged row never prevents the others from loading.
///
/// The store deliberately does not sit on `RecordStore`: knowledge writes are
/// independent of the meeting archive and must not wait for a draft or a
/// recording save. `LocalStore` already serializes each transaction.
enum KnowledgeStore {
  enum Row: String, CaseIterable {
    case item
    case evidence
    case event
    case relationship
    case job
  }

  static let prefix = "memoraKnowledge.v1."
  static let maximumRowsPerScan = 200_000
  static let maximumItems = 50_000

  static func key(_ row: Row, _ identifier: String) -> String {
    prefix + row.rawValue + "." + identifier
  }

  /// SQLite compares these keys as bytes, so the next character after the
  /// prefix is enough to bound a scan of one row kind.
  static func range(_ row: Row) -> (lower: String, upper: String) {
    let lower = prefix + row.rawValue + "."
    return (lower, lower + "\u{10FFFF}")
  }

  struct Load {
    var snapshot: KnowledgeSnapshot
    var unreadableRows: Int
  }

  /// Reads every knowledge row. A row that cannot be decoded is counted and
  /// left alone: the app keeps working from the rows it can read and never
  /// rewrites the unreadable one with an empty value.
  static func load(from store: LocalStore = .shared) throws -> Load {
    var snapshot = KnowledgeSnapshot()
    var unreadable = 0
    var itemCount = 0

    func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
      guard let value = try? JSONDecoder().decode(type, from: data) else {
        unreadable += 1
        return nil
      }
      return value
    }

    _ = try store.scanDocuments(inKeyRange: range(.item)) { _, data in
      guard itemCount < maximumItems else { return }
      guard let value = try? JSONDecoder().decode(KnowledgeItem.self, from: data) else {
        unreadable += 1
        return
      }
      snapshot.items.append(value)
      itemCount += 1
    }
    _ = try store.scanDocuments(inKeyRange: range(.evidence)) { _, data in
      if let value = decode(KnowledgeEvidence.self, data) { snapshot.evidence.append(value) }
    }
    _ = try store.scanDocuments(inKeyRange: range(.event)) { _, data in
      if let value = decode(KnowledgeEvent.self, data) { snapshot.events.append(value) }
    }
    _ = try store.scanDocuments(inKeyRange: range(.relationship)) { _, data in
      if let value = decode(KnowledgeRelationship.self, data) { snapshot.relationships.append(value) }
    }
    _ = try store.scanDocuments(inKeyRange: range(.job)) { _, data in
      if let value = decode(KnowledgeExtractionJob.self, data) { snapshot.jobs.append(value) }
    }
    return Load(snapshot: snapshot.sanitized(), unreadableRows: unreadable)
  }

  /// The rows one extraction adds. The caller builds the whole set, so an item,
  /// its evidence, its event and its job land in one transaction.
  struct Batch: Sendable {
    var items: [KnowledgeItem] = []
    var evidence: [KnowledgeEvidence] = []
    var events: [KnowledgeEvent] = []
    var relationships: [KnowledgeRelationship] = []
    var jobs: [KnowledgeExtractionJob] = []
    var removedItemIDs: [UUID] = []
    var removedEvidenceIDs: [UUID] = []
    var removedEventIDs: [UUID] = []
    var removedRelationshipIDs: [UUID] = []

    var isEmpty: Bool {
      items.isEmpty && evidence.isEmpty && events.isEmpty && relationships.isEmpty && jobs.isEmpty
        && removedItemIDs.isEmpty && removedEvidenceIDs.isEmpty && removedEventIDs.isEmpty
        && removedRelationshipIDs.isEmpty
    }
  }

  static func commit(_ batch: Batch, to store: LocalStore = .shared) throws {
    guard !batch.isEmpty else { return }
    var writes: [(key: String, data: Data)] = []
    let encoder = JSONEncoder()
    for item in batch.items { writes.append((key(.item, item.id.uuidString), try encoder.encode(item))) }
    for evidence in batch.evidence { writes.append((key(.evidence, evidence.id.uuidString), try encoder.encode(evidence))) }
    for event in batch.events { writes.append((key(.event, event.id.uuidString), try encoder.encode(event))) }
    for relationship in batch.relationships {
      writes.append((key(.relationship, relationship.id.uuidString), try encoder.encode(relationship)))
    }
    for job in batch.jobs { writes.append((key(.job, job.key), try encoder.encode(job))) }
    var removals = batch.removedItemIDs.map { key(.item, $0.uuidString) }
    removals += batch.removedEvidenceIDs.map { key(.evidence, $0.uuidString) }
    removals += batch.removedEventIDs.map { key(.event, $0.uuidString) }
    removals += batch.removedRelationshipIDs.map { key(.relationship, $0.uuidString) }
    try store.applyBatch(writes: writes, removing: removals)
  }

  /// The encoded rows of a snapshot, for a backup restore that must land in
  /// the same transaction as the records.
  static func encodedRows(_ snapshot: KnowledgeSnapshot) throws -> [(key: String, data: Data)] {
    let encoder = JSONEncoder()
    var rows: [(key: String, data: Data)] = []
    for item in snapshot.items { rows.append((key(.item, item.id.uuidString), try encoder.encode(item))) }
    for evidence in snapshot.evidence { rows.append((key(.evidence, evidence.id.uuidString), try encoder.encode(evidence))) }
    for event in snapshot.events { rows.append((key(.event, event.id.uuidString), try encoder.encode(event))) }
    for relationship in snapshot.relationships {
      rows.append((key(.relationship, relationship.id.uuidString), try encoder.encode(relationship)))
    }
    return rows
  }

  /// Every stored knowledge key, so a restore starts from a known-empty layer
  /// rather than mixing two packages.
  static func storedKeys(from store: LocalStore = .shared) throws -> [String] {
    var keys: [String] = []
    for row in Row.allCases {
      _ = try store.scanDocuments(inKeyRange: range(row)) { key, _ in keys.append(key) }
    }
    return keys
  }

  /// The same commit off the caller's turn, so a finished summary never waits
  /// on the knowledge write.
  static func commitAsync(_ batch: Batch) async throws {
    guard !batch.isEmpty else { return }
    try await Task.detached(priority: .utility) {
      try KnowledgeStore.commit(batch)
    }.value
  }

  /// Removes every derived row for one original. Used when the original is
  /// deleted, not when its folder changes.
  static func removalBatch(forSource sourceID: UUID, in snapshot: KnowledgeSnapshot) -> Batch {
    var batch = Batch()
    let itemIDs = Set(snapshot.items.filter { $0.sourceIDs.contains(sourceID) }.map(\.id))
    batch.removedItemIDs = Array(itemIDs)
    batch.removedEvidenceIDs = snapshot.evidence.filter { $0.sourceID == sourceID }.map(\.id)
    batch.removedEventIDs = snapshot.events.filter { itemIDs.contains($0.knowledgeItemID) }.map(\.id)
    batch.removedRelationshipIDs = snapshot.relationships.filter {
      itemIDs.contains($0.fromID) || itemIDs.contains($0.toID)
    }.map(\.id)
    return batch
  }
}
