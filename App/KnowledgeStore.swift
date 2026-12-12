import Foundation

/// Row-per-record storage for everything the Intelligence Layer derives. One
/// item, event, evidence or job is one document, so a save writes only what
/// changed and a damaged row never prevents the others from loading.
///
/// The store deliberately does not sit on `RecordStore`: knowledge writes are
/// independent of the meeting archive and must not wait for a draft or a
/// recording save. `LocalStore` already serializes each transaction.
///
/// Every commit is conditional on the layer's generation row. Two writers that
/// overlap — the app and a second process, an extraction and a review — cannot
/// each believe they saw the same rows: the second commit is refused instead of
/// overwriting the first.
enum KnowledgeStore {
  enum Row: String, CaseIterable {
    case item
    case evidence
    case event
    case relationship
    case job
  }

  static let prefix = "memoraKnowledge.v1."
  static let generationKey = prefix + "generation"
  static let maximumRowsPerScan = 200_000
  static let maximumItems = 50_000
  static let maximumEvidence = 200_000
  static let maximumEvents = 200_000
  static let maximumRelationships = 100_000
  static let maximumJobs = 4_000

  /// Terminal jobs older than this are removed; the layer keeps the recent
  /// history a person could still consult, not every attempt forever.
  static let maximumJobAge: TimeInterval = 90 * 24 * 60 * 60
  static let maximumJobsPerSource = 8

  enum Failure: Error, Equatable {
    /// The stored generation is not the one the caller planned from.
    case conflict
    /// The store could not answer, so nothing was written.
    case storage
  }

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
    /// Rows above a bound were left on disk but not loaded. A bounded layer is
    /// reported rather than silently presented as complete.
    var truncatedRows: Int
    var generation: Int
  }

  /// Reads every knowledge row. A row that cannot be decoded is counted and
  /// left alone: the app keeps working from the rows it can read and never
  /// rewrites the unreadable one with an empty value. A store that cannot be
  /// read throws; callers must not turn that into "no knowledge".
  static func load(from store: LocalStore = .shared) throws -> Load {
    var snapshot = KnowledgeSnapshot()
    var unreadable = 0
    var truncated = 0

    func decode<T: Decodable>(_ type: T.Type, _ data: Data) -> T? {
      guard let value = try? JSONDecoder().decode(type, from: data) else {
        unreadable += 1
        return nil
      }
      return value
    }

    func scan<T: Decodable>(_ row: Row, maximum: Int, into append: (T) -> Void) throws {
      var count = 0
      _ = try store.scanDocuments(inKeyRange: range(row)) { _, data in
        guard count < maximum else {
          truncated += 1
          return
        }
        guard let value = try? JSONDecoder().decode(T.self, from: data) else {
          unreadable += 1
          return
        }
        append(value)
        count += 1
      }
    }

    try scan(Row.item, maximum: maximumItems) { snapshot.items.append($0 as KnowledgeItem) }
    try scan(Row.evidence, maximum: maximumEvidence) { snapshot.evidence.append($0 as KnowledgeEvidence) }
    try scan(Row.event, maximum: maximumEvents) { snapshot.events.append($0 as KnowledgeEvent) }
    try scan(Row.relationship, maximum: maximumRelationships) {
      snapshot.relationships.append($0 as KnowledgeRelationship)
    }
    try scan(Row.job, maximum: maximumJobs) { snapshot.jobs.append($0 as KnowledgeExtractionJob) }

    return Load(snapshot: snapshot.sanitized(), unreadableRows: unreadable,
                truncatedRows: truncated, generation: try generation(in: store))
  }

  static func generation(in store: LocalStore = .shared) throws -> Int {
    switch store.readOutcome(generationKey) {
    case .missing: return 0
    case .data(let data): return Int(String(decoding: data, as: UTF8.self)) ?? 0
    case .failed: throw Failure.storage
    }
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
    var removedJobKeys: [String] = []

    var isEmpty: Bool {
      items.isEmpty && evidence.isEmpty && events.isEmpty && relationships.isEmpty && jobs.isEmpty
        && removedItemIDs.isEmpty && removedEvidenceIDs.isEmpty && removedEventIDs.isEmpty
        && removedRelationshipIDs.isEmpty && removedJobKeys.isEmpty
    }
  }

  /// Writes `batch` only when the layer is still at `generation`. Returns the
  /// generation the write produced; a conflict writes nothing.
  @discardableResult
  static func commit(_ batch: Batch, generation: Int, to store: LocalStore = .shared) throws -> Int {
    guard !batch.isEmpty else { return generation }
    let expected: Data?
    switch store.readOutcome(generationKey) {
    case .missing: expected = nil
    case .data(let data): expected = data
    case .failed: throw Failure.storage
    }
    let stored = expected.flatMap { Int(String(decoding: $0, as: UTF8.self)) } ?? 0
    guard stored == generation else { throw Failure.conflict }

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
    removals += batch.removedJobKeys.map { prefix + Row.job.rawValue + "." + $0 }

    // The generation itself is written in the same transaction, and its
    // previous value is the condition the transaction checks.
    let next = stored + 1
    writes.append((generationKey, Data(String(next).utf8)))
    let applied = try store.applyBatch(writes: writes, removing: removals,
                                       expecting: [(generationKey, expected)])
    guard applied else { throw Failure.conflict }
    return next
  }

  /// The encoded rows of a snapshot, for a backup restore that must land in
  /// the same transaction as the records. Jobs are deliberately absent: an old
  /// request must not resume after a restore.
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
  static func commitAsync(_ batch: Batch, generation: Int) async throws -> Int {
    guard !batch.isEmpty else { return generation }
    return try await Task.detached(priority: .utility) {
      try KnowledgeStore.commit(batch, generation: generation)
    }.value
  }

  /// Removes every derived row for one original. Used when the original is
  /// deleted, not when its folder changes. Pending work for it is cancelled at
  /// the same time so a deleted record is never extracted later.
  static func removalBatch(forSource sourceID: UUID, in snapshot: KnowledgeSnapshot) -> Batch {
    var batch = Batch()
    let itemIDs = Set(snapshot.items.filter { $0.sourceIDs.contains(sourceID) }.map(\.id))
    batch.removedItemIDs = Array(itemIDs)
    batch.removedEvidenceIDs = snapshot.evidence.filter { $0.sourceID == sourceID }.map(\.id)
    batch.removedEventIDs = snapshot.events.filter { itemIDs.contains($0.knowledgeItemID) }.map(\.id)
    batch.removedRelationshipIDs = snapshot.relationships.filter {
      itemIDs.contains($0.fromID) || itemIDs.contains($0.toID)
    }.map(\.id)
    batch.removedJobKeys = snapshot.jobs.filter { $0.sourceID == sourceID }.map(\.key)
    return batch
  }

  struct JobPrunePlan: Equatable {
    var kept: [KnowledgeExtractionJob] = []
    var removedKeys: [String] = []
  }

  /// Keeps the jobs a person could still consult. Running and pending work is
  /// never removed by age, only by the per-source and total bounds; a terminal
  /// job past the age bound is dropped. A job for a record that no longer exists
  /// is dropped whatever its state.
  static func prune(_ jobs: [KnowledgeExtractionJob], now: Date = .now,
                    validMeetingIDs: Set<UUID>? = nil,
                    validSourceIDs: Set<UUID>? = nil) -> JobPrunePlan {
    var plan = JobPrunePlan()
    var groups: [String: [KnowledgeExtractionJob]] = [:]
    for job in jobs {
      if job.sourceType == .meeting, let validMeetingIDs,
         !validMeetingIDs.contains(job.sourceID) {
        plan.removedKeys.append(job.key)
        continue
      }
      if job.sourceType == .source, let validSourceIDs,
         !validSourceIDs.contains(job.sourceID) {
        plan.removedKeys.append(job.key)
        continue
      }
      let group = job.sourceType.rawValue + ":" + job.sourceID.uuidString
      groups[group, default: []].append(job)
    }
    for var group in groups.values {
      group.sort { $0.requestedAt > $1.requestedAt }
      var kept = 0
      for job in group {
        let expired = job.isTerminal && job.completedAt.map {
          now.timeIntervalSince($0) > maximumJobAge
        } == true
        if job.isTerminal && (expired || kept >= maximumJobsPerSource) {
          plan.removedKeys.append(job.key)
          continue
        }
        plan.kept.append(job)
        kept += 1
      }
    }
    plan.kept.sort { $0.requestedAt > $1.requestedAt }
    if plan.kept.count > maximumJobs {
      for job in plan.kept.dropFirst(maximumJobs) {
        plan.removedKeys.append(job.key)
      }
      plan.kept = Array(plan.kept.prefix(maximumJobs))
    }
    plan.kept.sort { $0.requestedAt < $1.requestedAt }
    return plan
  }
}
