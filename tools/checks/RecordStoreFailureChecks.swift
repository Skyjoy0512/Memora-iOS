import Foundation
import Synchronization

@main
struct RecordStoreFailureChecks {
  @MainActor static func main() async throws {
    try legacyMarkerChecks()
    try await falseTransactionResultChecks()
    try await draftQueueChecks()
    try RecordStore.saveNow("original", key: "record")
    try RecordStore.saveNow("draft", key: "draft")
    RecordStore.setFailureInjection(true)
    do {
      try await RecordStore.commitAsync(writes: [("record", Data("changed".utf8))], removing: ["draft"])
      preconditionFailure("Injected async failure reported success")
    } catch {}
    guard case .data(let original) = RecordStore.load("record"),
          case .data = RecordStore.load("draft") else {
      preconditionFailure("Failed async transaction changed existing values")
    }
    let originalValue = try JSONDecoder().decode(String.self, from: original)
    precondition(originalValue == "original")

    // Both requests run through the production queue; exactly one must fail.
    RecordStore.setFailureInjection(true)
    let first = Task { @MainActor in
      do { try await RecordStore.commitAsync(writes: [("first", Data("value".utf8))], removing: []); return true }
      catch { return false }
    }
    let second = Task { @MainActor in
      do { try await RecordStore.commitAsync(writes: [("second", Data("value".utf8))], removing: []); return true }
      catch { return false }
    }
    let results = await [first.value, second.value]
    precondition(results.filter { !$0 }.count == 1)
    try RecordStore.saveNow("recovered", key: "record")
    guard case .data(let recovered) = RecordStore.load("record") else { preconditionFailure() }
    let recoveredValue = try JSONDecoder().decode(String.self, from: recovered)
    precondition(recoveredValue == "recovered")
    let key = "editor.check"
    try DraftStore.saveAndWait("保存した本文", key: key)
    DraftStore.save("次の編集中の本文", key: key)
    DraftStore.clear(key, matching: "保存した本文")
    precondition(DraftStore.read(key) == .text("次の編集中の本文"), "A late completion erased a newer queued draft")
    DraftStore.clear(key, matching: "次の編集中の本文")
    precondition(DraftStore.read(key) == .absent)
    try RecordStore.saveDataNow(JSONEncoder().encode("旧形式"), key: DraftStore.storageKey(for: key))
    DraftStore.clear(key, matching: "旧形式")
    precondition(DraftStore.read(key) == .absent)
    let invalid = Data([1, 255])
    try RecordStore.saveDataNow(invalid, key: DraftStore.storageKey(for: key))
    precondition(DraftStore.read(key) == .unreadable)
    do {
      _ = try DraftStore.readAll(["absent.field", key])
      preconditionFailure("Unreadable field admitted a partially restored editor")
    } catch DraftStore.Failure.unreadable {}
    do {
      try DraftStore.saveAndWait("replacement", key: key)
      preconditionFailure("Unreadable draft was overwritten")
    } catch DraftStore.Failure.unreadable {}
    DraftStore.save("replacement", key: key)
    DraftStore.clear(key)
    DraftStore.clear(key, matching: "replacement")
    await RecordStore.flushAsync()
    guard case .data(let retained) = RecordStore.load(DraftStore.storageKey(for: key)) else { preconditionFailure("Unreadable draft was deleted") }
    precondition(retained == invalid)
    print("DraftStore checks: newer queued draft retention, matching clear, legacy clear, partial restore refusal and unreadable-byte protection passed")
    print("RecordStoreFailureChecks: passed (async rollback, concurrent one-shot failure, sync recovery)")
  }

  @MainActor static func legacyMarkerChecks() throws {
    let key = "fixture.legacy.\(UUID().uuidString)"
    let marker = key + ".migrated"
    let legacy = Data("legacy".utf8)
    UserDefaults.standard.register(defaults: [key: legacy])
    LocalStore.shared.failReads.withLock { _ = $0.insert(marker) }
    guard case .failed = RecordStore.load(key) else { preconditionFailure("An unreadable marker revived old data") }
    guard case .missing = LocalStore.shared.readOutcome(key) else { preconditionFailure("A failed read wrote a record") }
    LocalStore.shared.failReads.withLock { _ = $0.remove(marker) }

    RecordStore.setFailureInjection(true)
    guard case .failed = RecordStore.load(key), case .missing = LocalStore.shared.readOutcome(marker) else {
      preconditionFailure("A failed migration changed the migration state")
    }
    guard case .data(let migrated) = RecordStore.load(key), migrated == legacy else {
      preconditionFailure("An interrupted migration was not retryable")
    }
    try RecordStore.remove(key)
    guard case .absent = RecordStore.load(key) else { preconditionFailure("A deleted record reappeared") }

    let racingKey = key + ".race"
    let racingMarker = racingKey + ".migrated"
    let replacement = Data("concurrent save".utf8)
    UserDefaults.standard.register(defaults: [racingKey: legacy])
    LocalStore.shared.writesAfterNextRead.withLock { $0[racingMarker] = [racingKey: replacement] }
    guard case .data(let current) = RecordStore.load(racingKey), current == replacement,
          case .missing = LocalStore.shared.readOutcome(racingMarker) else {
      preconditionFailure("Legacy migration replaced a concurrent save")
    }
    print("RecordStoreFailureChecks: unreadable marker, retry, deletion protection and racing save passed")
  }

  @MainActor static func falseTransactionResultChecks() async throws {
    let kind = RecordKind.task
    let legacy = Data("[{\"id\":\"\(UUID().uuidString)\",\"title\":\"old\",\"isCompleted\":false}]".utf8)
    let replacement = Data("[{\"id\":\"\(UUID().uuidString)\",\"title\":\"raced\",\"isCompleted\":false}]".utf8)

    try LocalStore.shared.write(kind.collectionKey, data: legacy)
    RecordArchiveTransaction.resetInMemoryState()
    LocalStore.shared.writesAfterNextRead.withLock { $0[kind.collectionKey] = [kind.collectionKey: replacement] }
    var threw = false
    do {
      let next = Data("[{\"id\":\"\(UUID().uuidString)\",\"title\":\"next\",\"isCompleted\":false}]".utf8)
      try RecordStore.commitNow(writes: [(kind.collectionKey, next)], removing: [])
    } catch {
      threw = true
    }
    precondition(threw, "commitNow treated a false transaction result as success")
    try LocalStore.shared.remove(kind.collectionKey)

    try LocalStore.shared.write(kind.collectionKey, data: legacy)
    RecordArchiveTransaction.resetInMemoryState()
    LocalStore.shared.writesAfterNextRead.withLock { $0[kind.collectionKey] = [kind.collectionKey: replacement] }
    let failures = Mutex(0)
    let task = MemoraTask(id: UUID(), title: "saved", isCompleted: false)
    RecordStore.save([task], key: kind.collectionKey, onFailure: {
      failures.withLock { $0 += 1 }
    })
    await RecordStore.flushAsync()
    for _ in 0..<1000 where failures.withLock({ $0 }) == 0 {
      await Task.yield()
    }
    precondition(failures.withLock { $0 } == 1, "save treated a false transaction result as success")
    try LocalStore.shared.remove(kind.collectionKey)
  }

  @MainActor static func draftQueueChecks() async throws {
    let key = "queue.editor"
    let storageKey = DraftStore.storageKey(for: key)
    try DraftStore.saveAndWait("以前の本文", key: key)
    let first = QueueGateValue()
    RecordStore.save(first, key: "unrelated.large.write")
    await first.entered()
    DraftStore.save("入力した直後の本文", key: key)
    precondition(DraftStore.read(key) == .text("入力した直後の本文"))
    guard case .data(let committed) = RecordStore.load(storageKey) else { preconditionFailure() }
    precondition(committed != Data([1]) + Data("入力した直後の本文".utf8), "The queue was not actually blocked")
    first.release.signal()
    await RecordStore.flushAsync()
    precondition(DraftStore.read(key) == .text("入力した直後の本文"))

    // A synchronous business commit that settles a draft must invalidate it
    // before its delayed write acknowledgement can run on the main actor.
    DraftStore.save("保存する本文", key: key)
    try RecordStore.commitNow(writes: [("business.record", Data("saved".utf8))], removing: [storageKey])
    precondition(DraftStore.read(key) == .absent)
    await Task.yield()
    precondition(DraftStore.read(key) == .absent)

    // Completion of an earlier async commit must leave a newer queued draft.
    try DraftStore.saveAndWait("先の編集", key: key)
    let beforeCommit = QueueGateValue()
    RecordStore.save(beforeCommit, key: "before.commit")
    await beforeCommit.entered()
    var started = false
    let commit = Task { @MainActor in
      started = true
      try await RecordStore.commitAsync(writes: [], removing: [storageKey])
    }
    while !started { await Task.yield() }
    let afterCommit = QueueGateValue()
    RecordStore.save(afterCommit, key: "after.commit")
    DraftStore.save("次の編集", key: key)
    beforeCommit.release.signal()
    await afterCommit.entered()
    try await commit.value
    precondition(DraftStore.read(key) == .text("次の編集"))
    afterCommit.release.signal()
    await RecordStore.flushAsync()

    // Preserve input after an actual backend write failure, report once, and
    // keep that volatile value distinct from the unchanged committed bytes.
    let failures = Mutex(0)
    let observer = NotificationCenter.default.addObserver(forName: LocalSaveFailure.notification, object: nil, queue: nil) { _ in
      failures.withLock { $0 += 1 }
    }
    defer { NotificationCenter.default.removeObserver(observer) }
    LocalStore.shared.failWrites.withLock { _ = $0.insert(storageKey) }
    DraftStore.save("まだ保存できていない本文", key: key)
    await RecordStore.flushAsync()
    for _ in 0..<1000 {
      if failures.withLock({ $0 }) > 0 { break }
      await Task.yield()
    }
    precondition(failures.withLock { $0 } == 1, "Failed draft write was not reported")
    precondition(DraftStore.read(key) == .text("まだ保存できていない本文"))
    guard case .data(let old) = RecordStore.load(storageKey) else { preconditionFailure() }
    precondition(old == Data([1]) + Data("次の編集".utf8))
    LocalStore.shared.failWrites.withLock { _ = $0.remove(storageKey) }
    DraftStore.clear(key, matching: "次の編集")
    precondition(DraftStore.read(key) == .text("まだ保存できていない本文"), "Old success erased newer unsaved input")
    try DraftStore.saveAndWait("まだ保存できていない本文", key: key)
    guard case .data(let saved) = RecordStore.load(storageKey) else { preconditionFailure() }
    precondition(saved == Data([1]) + Data("まだ保存できていない本文".utf8))
    DraftStore.clear(key, matching: "まだ保存できていない本文")
    precondition(DraftStore.read(key) == .absent && failures.withLock { $0 } == 1)
    print("PASS: production draft queue ordering, immediate reopen behind a blocked encode, sync/async transaction settlement, failed-write input retention/report/retry; isolated backend, no app data")
  }
}

// An isolated backend prevents a command-line check from touching app data.
// The production RecordStore (including its queue and failure flag) is compiled unchanged.
final class LocalStore: Sendable {
  static let shared = LocalStore()
  enum StoreError: Error { case open(Int32), statement(Int32) }
  enum ReadOutcome { case missing, data(Data), failed }
  struct LedgerWrite: Equatable {
    var kind: String
    var id: String
    var updatedAt: Double
    var deletedAt: Double?
    var insertIfAbsent = false
  }
  private let documents = Mutex<[String: Data]>([:])
  let failWrites = Mutex<Set<String>>([])
  let failReads = Mutex<Set<String>>([])
  let writesAfterNextRead = Mutex<[String: [String: Data]]>([:])
  func prepare() throws {}
  func readOutcome(_ key: String) -> ReadOutcome {
    if failReads.withLock({ $0.contains(key) }) { return .failed }
    let writes = writesAfterNextRead.withLock { $0.removeValue(forKey: key) }
    return documents.withLock { values in
      let outcome = values[key].map(ReadOutcome.data) ?? .missing
      if let writes { values.merge(writes) { _, replacement in replacement } }
      return outcome
    }
  }
  func write(_ key: String, data: Data) throws {
    if failWrites.withLock({ $0.contains(key) }) { throw StoreError.statement(1) }
    documents.withLock { $0[key] = data }
  }
  func remove(_ key: String) throws { documents.withLock { _ = $0.removeValue(forKey: key) } }
  func applyBatch(writes: [(key: String, data: Data)], removing: [String]) throws {
    _ = try applyBatch(writes: writes, removing: removing, expecting: [])
  }
  func applyBatch(writes: [(key: String, data: Data)], removing: [String],
                  expecting expected: [(key: String, data: Data?)]) throws -> Bool {
    try applyBatch(writes: writes, removing: removing, expecting: expected, ledger: [])
  }
  func applyBatch(writes: [(key: String, data: Data)], removing: [String],
                  expecting expected: [(key: String, data: Data?)],
                  ledger: [LedgerWrite]) throws -> Bool {
    let failing = writes.contains { write in
      failWrites.withLock { $0.contains(write.key) }
    }
    if failing { throw StoreError.statement(1) }
    return documents.withLock { values in
      guard expected.allSatisfy({ values[$0.key] == $0.data }) else { return false }
      for (key, data) in writes { values[key] = data }
      for key in removing { values.removeValue(forKey: key) }
      return true
    }
  }
  func scanDocuments(inKeyRange range: (lower: String, upper: String),
                     _ visit: (String, Data) throws -> Void) throws -> Int {
    let snapshot = documents.withLock { $0 }
    var count = 0
    for key in snapshot.keys.sorted() where key >= range.lower && key < range.upper {
      try visit(key, snapshot[key]!)
      count += 1
    }
    return count
  }
  func readLedger() -> [LedgerWrite]? { [] }
}

final class QueueGateValue: Encodable, Sendable {
  let started = DispatchSemaphore(value: 0)
  let release = DispatchSemaphore(value: 0)
  func encode(to encoder: Encoder) throws {
    started.signal()
    precondition(release.wait(timeout: .now() + 15) == .success, "Queue gate was not released")
    var value = encoder.singleValueContainer()
    try value.encode("unrelated value")
  }
  func entered() async {
    let entered = await withCheckedContinuation { continuation in
      DispatchQueue.global().async {
        continuation.resume(returning: self.started.wait(timeout: .now() + 15) == .success)
      }
    }
    precondition(entered, "Queue gate did not start")
  }
}

enum MediaFiles {
  static func resolve(_ name: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { nil }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}
