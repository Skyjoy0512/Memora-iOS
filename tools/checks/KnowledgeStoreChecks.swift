import Foundation

/// The storage contract of the Intelligence Layer: a job state is durable
/// before and after the work, a result and its success land together, a stale
/// writer is refused, and a damaged row never hides the rows that still read.
@main
struct KnowledgeStoreChecks {
  static func main() throws {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("memora-knowledge-store-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let store = LocalStore(fileURL: directory.appendingPathComponent("store.sqlite"))
    try store.prepare()

    try checkJobStatesPersist(store)
    try checkSuccessLandsTogether(store)
    try checkGenerationRefusesStaleWriter(store)
    try checkCorruptRowIsIsolated(store)
    try checkPruning(store)
    try checkRestoreRows(store)
    print("KnowledgeStoreChecks: passed (durable job states, atomic success, generation conflict, corrupt-row isolation, pruning, restore rows)")
  }

  static func job(_ revision: String = "r1", state: KnowledgeExtractionState = .pending,
                  at date: Date = .now) -> KnowledgeExtractionJob {
    KnowledgeExtractionJob(sourceType: .meeting, sourceID: UUID(), sourceRevision: revision,
                           extractionVersion: 1, state: state, requestedAt: date)
  }

  static func checkJobStatesPersist(_ store: LocalStore) throws {
    let source = UUID()
    var generation = try KnowledgeStore.generation(in: store)
    var expected: [KnowledgeExtractionState] = []
    for state in [KnowledgeExtractionState.pending, .running, .failed, .skipped, .cancelled, .succeeded] {
      var value = KnowledgeExtractionJob(sourceType: .meeting, sourceID: source,
                                         sourceRevision: "r-" + state.rawValue,
                                         extractionVersion: 1, state: state)
      value.retryCount = 1
      if state == .running { value.attemptID = UUID(); value.startedAt = .now }
      if state != .pending && state != .running { value.completedAt = .now }
      var batch = KnowledgeStore.Batch()
      batch.jobs = [value]
      generation = try KnowledgeStore.commit(batch, generation: generation, to: store)
      expected.append(state)
      let loaded = try KnowledgeStore.load(from: store)
      let matching = loaded.snapshot.jobs.filter { $0.sourceID == source && $0.sourceRevision == value.sourceRevision }
      precondition(matching.count == 1, "the \(state.rawValue) job did not survive a reload")
      precondition(matching[0].state == state, "the \(state.rawValue) job came back as \(matching[0].state)")
      precondition(loaded.generation == generation, "the generation did not move with the write")
    }
    let loaded = try KnowledgeStore.load(from: store)
    precondition(loaded.snapshot.jobs.filter { $0.sourceID == source }.count == expected.count)
  }

  static func checkSuccessLandsTogether(_ store: LocalStore) throws {
    let generation = try KnowledgeStore.generation(in: store)
    let source = UUID()
    let evidence = KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                     excerpt: "予算は500万円で承認", sourceRevision: "r1",
                                     extractionVersion: KnowledgeLayer.extractionVersion)
    let item = KnowledgeItem(kind: .decision, subjectKey: "topic:budget",
                             subject: "予算", currentValue: "予算は500万円で承認",
                             status: .active, origin: .summaryExtraction,
                             effectiveAt: .now, evidenceIDs: [evidence.id], sourceIDs: [source])
    let event = KnowledgeEvent(knowledgeItemID: item.id, eventType: .established,
                               newValue: item.currentValue, effectiveAt: .now,
                               evidenceIDs: [evidence.id], origin: .summaryExtraction)
    var job = KnowledgeExtractionJob(sourceType: .meeting, sourceID: source,
                                     sourceRevision: "r1", extractionVersion: 1)
    _ = job.start()
    job.succeed()
    var batch = KnowledgeStore.Batch()
    batch.items = [item]
    batch.evidence = [evidence]
    batch.events = [event]
    batch.jobs = [job]
    _ = try KnowledgeStore.commit(batch, generation: generation, to: store)

    let loaded = try KnowledgeStore.load(from: store)
    precondition(loaded.snapshot.items.contains { $0.id == item.id })
    precondition(loaded.snapshot.evidence.contains { $0.id == evidence.id })
    precondition(loaded.snapshot.events.contains { $0.id == event.id })
    precondition(loaded.snapshot.jobs.contains { $0.key == job.key && $0.state == .succeeded })
  }

  static func checkGenerationRefusesStaleWriter(_ store: LocalStore) throws {
    let generation = try KnowledgeStore.generation(in: store)
    let source = UUID()
    var first = KnowledgeStore.Batch()
    first.evidence = [KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                        excerpt: "先に書いた根拠", sourceRevision: "r1",
                                        extractionVersion: 1)]
    _ = try KnowledgeStore.commit(first, generation: generation, to: store)

    var stale = KnowledgeStore.Batch()
    stale.evidence = [KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                        excerpt: "遅れて書いた根拠", sourceRevision: "r2",
                                        extractionVersion: 1)]
    var refused = false
    do {
      _ = try KnowledgeStore.commit(stale, generation: generation, to: store)
    } catch KnowledgeStore.Failure.conflict {
      refused = true
    }
    precondition(refused, "a stale writer overwrote a newer generation")
    let loaded = try KnowledgeStore.load(from: store)
    precondition(!loaded.snapshot.evidence.contains { $0.excerpt == "遅れて書いた根拠" },
                 "a refused write still landed")
  }

  static func checkCorruptRowIsIsolated(_ store: LocalStore) throws {
    let generation = try KnowledgeStore.generation(in: store)
    let source = UUID()
    let good = KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                 excerpt: "読める根拠", sourceRevision: "r1",
                                 extractionVersion: 1)
    var batch = KnowledgeStore.Batch()
    batch.evidence = [good]
    _ = try KnowledgeStore.commit(batch, generation: generation, to: store)
    try store.write(KnowledgeStore.key(.evidence, UUID().uuidString),
                    data: Data("{not json".utf8))

    let loaded = try KnowledgeStore.load(from: store)
    precondition(loaded.unreadableRows >= 1, "a corrupt row was not reported")
    precondition(loaded.snapshot.evidence.contains { $0.id == good.id },
                 "a corrupt row hid the readable rows")
  }

  static func checkPruning(_ store: LocalStore) throws {
    let now = Date.now
    let source = UUID()
    var old = KnowledgeExtractionJob(sourceType: .meeting, sourceID: source,
                                     sourceRevision: "old", extractionVersion: 1,
                                     requestedAt: now.addingTimeInterval(-120 * 24 * 3600))
    _ = old.start(at: now.addingTimeInterval(-120 * 24 * 3600))
    old.succeed(at: now.addingTimeInterval(-120 * 24 * 3600))
    var live = KnowledgeExtractionJob(sourceType: .meeting, sourceID: UUID(),
                                      sourceRevision: "live", extractionVersion: 1)
    _ = live.start()
    let missing = KnowledgeExtractionJob(sourceType: .meeting, sourceID: UUID(),
                                         sourceRevision: "gone", extractionVersion: 1)
    let validSource = UUID()
    let validSourceJob = KnowledgeExtractionJob(sourceType: .source, sourceID: validSource,
                                                sourceRevision: "r1", extractionVersion: 1)
    let deletedSourceJob = KnowledgeExtractionJob(sourceType: .source, sourceID: UUID(),
                                                  sourceRevision: "r1", extractionVersion: 1)
    let plan = KnowledgeStore.prune([old, live, missing, validSourceJob, deletedSourceJob],
                                    now: now,
                                    validMeetingIDs: [source, live.sourceID],
                                    validSourceIDs: [validSource])
    precondition(plan.removedKeys.contains(old.key), "an expired job was kept")
    precondition(plan.removedKeys.contains(missing.key), "a job for a deleted record was kept")
    precondition(plan.removedKeys.contains(deletedSourceJob.key),
                 "a job for a deleted source was kept")
    precondition(plan.kept.contains { $0.key == live.key }, "a running job was pruned")
    precondition(plan.kept.contains { $0.key == validSourceJob.key },
                 "a live source job was pruned")
  }

  static func checkRestoreRows(_ store: LocalStore) throws {
    let source = UUID()
    let evidence = KnowledgeEvidence(sourceType: .meeting, sourceID: source,
                                     excerpt: "復元する根拠", sourceRevision: "r1",
                                     extractionVersion: 1)
    let item = KnowledgeItem(kind: .decision, subjectKey: "topic:restore",
                             subject: "復元", currentValue: "復元する根拠",
                             status: .active, origin: .summaryExtraction,
                             effectiveAt: .now, evidenceIDs: [evidence.id], sourceIDs: [source])
    let snapshot = KnowledgeSnapshot(items: [item], evidence: [evidence])
    let rows = try KnowledgeStore.encodedRows(snapshot)
    precondition(rows.count == 2)
    precondition(!rows.contains { $0.key.hasPrefix(KnowledgeStore.prefix + "job.") },
                 "a backup carried a device job")
    let keys = try KnowledgeStore.storedKeys(from: store)
    precondition(keys.allSatisfy { $0.hasPrefix(KnowledgeStore.prefix) })
    precondition(!keys.contains(KnowledgeStore.generationKey),
                 "a restore would delete the generation row it depends on")
  }
}
