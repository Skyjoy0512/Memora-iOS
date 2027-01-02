import Foundation
import SQLite3
#if os(iOS)
import UIKit
#endif

/// The app's structured data, kept in the system SQLite database inside the app
/// container. Settings stay in `UserDefaults`; media files live beside it.
///
/// Access is serialized with a lock rather than an actor: the model loads its
/// documents synchronously while it is created, and an actor would force that
/// load to become asynchronous with a loading state in every screen.
final class LocalStore {
  static let shared = LocalStore()

  enum StoreError: Error {
    case open(Int32)
    case statement(Int32)
    case filesystem
  }

  private let lock = NSLock()
  private var db: OpaquePointer?
  private var statements: [String: OpaquePointer] = [:]
  private let fileURL: URL

  init(fileURL: URL? = nil) {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    self.fileURL = fileURL ?? base
      .appendingPathComponent("Memora", isDirectory: true)
      .appendingPathComponent("memora.sqlite")
  }

  deinit {
    for statement in statements.values { sqlite3_finalize(statement) }
    if let db { sqlite3_close(db) }
  }

  /// Opens (and creates) the database. Safe to call more than once.
  func prepare() throws {
    lock.lock()
    defer { lock.unlock() }
    try protectFiles()
    guard db == nil else { return }

    var handle: OpaquePointer?
    let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
    let status = sqlite3_open_v2(fileURL.path, &handle, flags, nil)
    guard status == SQLITE_OK, let handle else {
      if let handle { sqlite3_close(handle) }
      throw StoreError.open(status)
    }
    db = handle

    do {
      try exec("PRAGMA journal_mode = WAL;")
      try exec("""
      CREATE TABLE IF NOT EXISTS documents (
        key TEXT PRIMARY KEY,
        data BLOB NOT NULL,
        updated_at REAL NOT NULL
      );
      CREATE TABLE IF NOT EXISTS record_ledger (
        kind TEXT NOT NULL,
        record_id TEXT NOT NULL,
        updated_at REAL NOT NULL,
        deleted_at REAL,
        PRIMARY KEY (kind, record_id)
      );
      """)
      try protectFiles()
    } catch {
      sqlite3_close(handle)
      db = nil
      throw error
    }
  }

  /// The database and its side files hold every record, so the folder that
  /// contains them stays complete-protected and out of device backups. Files
  /// that do not exist yet are fine: SQLite creates them on demand.
  private func protectFiles() throws {
    let manager = FileManager.default
    var folder = fileURL.deletingLastPathComponent()
    // Data protection is a device contract: on the Mac the same attribute
    // leaves the folder SQLite cannot open, which would break host test
    // harnesses. Backup exclusion applies everywhere.
    #if os(iOS)
    let protection: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.complete]
    #else
    let protection: [FileAttributeKey: Any] = [:]
    #endif
    do {
      var isDirectory: ObjCBool = false
      if manager.fileExists(atPath: folder.path, isDirectory: &isDirectory) {
        guard isDirectory.boolValue else { throw StoreError.filesystem }
      } else {
        try manager.createDirectory(
          at: folder,
          withIntermediateDirectories: true,
          attributes: protection.isEmpty ? nil : protection
        )
      }

      if !protection.isEmpty {
        try manager.setAttributes(protection, ofItemAtPath: folder.path)
      }

      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      try folder.setResourceValues(values)

      guard !protection.isEmpty else { return }
      for path in [
        fileURL.path,
        fileURL.path + "-wal",
        fileURL.path + "-shm",
      ] where manager.fileExists(atPath: path) {
        try manager.setAttributes(protection, ofItemAtPath: path)
      }
    } catch let error as StoreError {
      throw error
    } catch {
      throw StoreError.filesystem
    }
  }

  /// What a read found: the document, nothing stored, or a store that could not
  /// answer. The three are kept apart because "nothing stored" may be a first
  /// run, while a failure must never be treated as one.
  enum ReadOutcome {
    case missing
    case data(Data)
    case failed
  }

  func readOutcome(_ key: String) -> ReadOutcome {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { return .failed }

    let statement: OpaquePointer
    do { statement = try prepared("SELECT data FROM documents WHERE key = ?;") }
    catch { return .failed }
    defer { reset(statement) }

    guard sqlite3_bind_text(statement, 1, key, -1, Self.transient) == SQLITE_OK else { return .failed }
    switch sqlite3_step(statement) {
    case SQLITE_DONE:
      return .missing
    case SQLITE_ROW:
      let count = Int(sqlite3_column_bytes(statement, 0))
      guard let bytes = sqlite3_column_blob(statement, 0) else {
        // SQLite has no byte pointer for an existing empty blob. Calling it
        // missing can revive legacy data or overwrite a damaged document.
        return count == 0 && sqlite3_column_type(statement, 0) == SQLITE_BLOB
          ? .data(Data()) : .failed
      }
      return .data(Data(bytes: bytes, count: count))
    default:
      return .failed
    }
  }

  /// Detect both writes on this connection and changes committed by another
  /// process before reusing a bounded, derived in-memory document.
  var changeToken: String? {
    lock.lock()
    defer { lock.unlock() }
    guard let db, let statement = try? prepared("PRAGMA data_version;") else { return nil }
    defer { reset(statement) }
    guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
    return "\(sqlite3_total_changes64(db)):\(sqlite3_column_int64(statement, 0))"
  }

  /// Replaces the document for `key` inside a transaction, so a failure leaves
  /// the previous version in place.
  func write(_ key: String, data: Data) throws {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { throw StoreError.open(0) }

    try exec("BEGIN IMMEDIATE;")
    do {
      try writeLocked(key, data: data)
      try exec("COMMIT;")
    } catch {
      try? exec("ROLLBACK;")
      throw error
    }
  }

  /// Writes several documents in one transaction, so an operation that spans
  /// more than one document (moving a record to the trash, say) lands completely
  /// or not at all.
  func writeBatch(_ documents: [(key: String, data: Data)]) throws {
    try applyBatch(writes: documents, removing: [])
  }

  /// Writes and removes documents in one transaction, so a commit that both
  /// stores a record and discards its draft cannot leave the two disagreeing.
  func applyBatch(writes: [(key: String, data: Data)], removing removals: [String]) throws {
    _ = try applyBatch(writes: writes, removing: removals, expecting: [])
  }

  /// One change to the sync ledger, applied in the same transaction as the
  /// record documents it describes.
  struct LedgerWrite: Equatable {
    var kind: String
    var id: String
    var updatedAt: Double
    var deletedAt: Double?
    var insertIfAbsent = false
  }

  /// Mutates only the expected versions. A nil expected payload means absent.
  /// Checking under the writer transaction also covers updates by another process.
  func applyBatch(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    expecting expected: [(key: String, data: Data?)]
  ) throws -> Bool {
    try applyBatch(writes: writes, removing: removals, expecting: expected, ledger: [])
  }

  /// Applies record documents, removals and ledger changes in one SQLite
  /// transaction, so a record can never land without its ledger row or the
  /// other way around.
  func applyBatch(
    writes: [(key: String, data: Data)],
    removing removals: [String],
    expecting expected: [(key: String, data: Data?)],
    ledger: [LedgerWrite]
  ) throws -> Bool {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { throw StoreError.open(0) }
    guard !writes.isEmpty || !removals.isEmpty || !expected.isEmpty || !ledger.isEmpty else { return true }

    try exec("BEGIN IMMEDIATE;")
    do {
      for (key, data) in expected {
        guard try matchesLocked(key, expected: data) else {
          try exec("ROLLBACK;")
          return false
        }
      }
      for document in writes {
        try writeLocked(document.key, data: document.data)
      }
      for key in removals {
        try removeLocked(key)
      }
      for change in ledger {
        try writeLedgerLocked(change)
      }
      try exec("COMMIT;")
      return true
    } catch {
      try? exec("ROLLBACK;")
      throw error
    }
  }

  private func writeLedgerLocked(_ change: LedgerWrite) throws {
    guard let db else { throw StoreError.open(0) }
    let sql = change.insertIfAbsent
      ? "INSERT OR IGNORE INTO record_ledger (kind, record_id, updated_at, deleted_at) VALUES (?, ?, ?, ?);"
      : "INSERT INTO record_ledger (kind, record_id, updated_at, deleted_at) VALUES (?, ?, ?, ?) "
        + "ON CONFLICT(kind, record_id) DO UPDATE SET updated_at = excluded.updated_at, deleted_at = excluded.deleted_at;"
    let statement = try prepared(sql)
    defer { reset(statement) }
    try checkBind(sqlite3_bind_text(statement, 1, change.kind, -1, Self.transient))
    try checkBind(sqlite3_bind_text(statement, 2, change.id, -1, Self.transient))
    try checkBind(sqlite3_bind_double(statement, 3, change.updatedAt))
    if let deletedAt = change.deletedAt {
      try checkBind(sqlite3_bind_double(statement, 4, deletedAt))
    } else {
      try checkBind(sqlite3_bind_null(statement, 4))
    }
    guard sqlite3_step(statement) == SQLITE_DONE else {
      throw StoreError.statement(sqlite3_errcode(db))
    }
  }

  /// Every ledger row, ordered by kind and id. A failed read returns nil so a
  /// caller never mistakes an unavailable table for an empty ledger.
  func readLedger() -> [LedgerWrite]? {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { return nil }
    let statement: OpaquePointer
    do {
      statement = try prepared("SELECT kind, record_id, updated_at, deleted_at FROM record_ledger ORDER BY kind, record_id;")
    } catch { return nil }
    defer { reset(statement) }
    var rows: [LedgerWrite] = []
    while true {
      switch sqlite3_step(statement) {
      case SQLITE_ROW:
        guard let kindText = sqlite3_column_text(statement, 0),
              let idText = sqlite3_column_text(statement, 1) else { return nil }
        let deleted: Double? = sqlite3_column_type(statement, 3) == SQLITE_NULL
          ? nil : sqlite3_column_double(statement, 3)
        rows.append(LedgerWrite(kind: String(cString: kindText), id: String(cString: idText),
                                updatedAt: sqlite3_column_double(statement, 2), deletedAt: deleted))
      case SQLITE_DONE:
        return rows
      default:
        return nil
      }
    }
  }

  private func matchesLocked(_ key: String, expected: Data?) throws -> Bool {
    let sql = expected == nil
      ? "SELECT 1 FROM documents WHERE key = ?;"
      : "SELECT 1 FROM documents WHERE key = ? AND data = ?;"
    let statement = try prepared(sql)
    return try (expected ?? Data()).withUnsafeBytes { buffer in
      defer { reset(statement) }
      try checkBind(sqlite3_bind_text(statement, 1, key, -1, Self.transient))
      if expected != nil { try bindBlob(buffer, to: statement, at: 2) }
      switch sqlite3_step(statement) {
      case SQLITE_ROW: return expected != nil
      case SQLITE_DONE: return expected == nil
      case let failure: throw StoreError.statement(failure)
      }
    }
  }

  /// One document write. The caller holds the lock and the transaction.
  private func writeLocked(_ key: String, data: Data) throws {
    guard let db else { throw StoreError.open(0) }

    let statement = try prepared("INSERT OR REPLACE INTO documents (key, data, updated_at) VALUES (?, ?, ?);")
    try data.withUnsafeBytes { buffer in
      // SQLITE_STATIC keeps SQLite from copying the whole document. Clear the
      // bindings before the buffer goes out of scope, including on failure.
      defer { reset(statement) }

      try checkBind(sqlite3_bind_text(statement, 1, key, -1, Self.transient))
      try bindBlob(buffer, to: statement, at: 2)
      try checkBind(sqlite3_bind_double(statement, 3, Date().timeIntervalSince1970))

      guard sqlite3_step(statement) == SQLITE_DONE else {
        throw StoreError.statement(sqlite3_errcode(db))
      }
    }
  }

  /// Streams the documents whose key falls in `range`, in key order. The store
  /// keeps every record as its own document, so a caller that owns a key
  /// namespace can read it back without one round trip per key. The visit runs
  /// under the store's lock, so it must only decode and copy.
  func scanDocuments(
    inKeyRange range: (lower: String, upper: String),
    _ visit: (String, Data) throws -> Void
  ) throws -> Int {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { throw StoreError.open(0) }
    let statement = try prepared(
      "SELECT key, data FROM documents WHERE key >= ? AND key < ? ORDER BY key;")
    defer { reset(statement) }
    try checkBind(sqlite3_bind_text(statement, 1, range.lower, -1, Self.transient))
    try checkBind(sqlite3_bind_text(statement, 2, range.upper, -1, Self.transient))
    var count = 0
    while true {
      switch sqlite3_step(statement) {
      case SQLITE_ROW:
        guard let keyText = sqlite3_column_text(statement, 0) else {
          throw StoreError.filesystem
        }
        let key = String(cString: keyText)
        let bytes = Int(sqlite3_column_bytes(statement, 1))
        let data = sqlite3_column_blob(statement, 1).map { Data(bytes: $0, count: bytes) } ?? Data()
        try visit(key, data)
        count += 1
      case SQLITE_DONE:
        return count
      case let failure:
        throw StoreError.statement(failure)
      }
    }
  }

  func remove(_ key: String) throws {
    lock.lock()
    defer { lock.unlock() }
    guard db != nil else { throw StoreError.open(0) }
    try removeLocked(key)
  }

  /// One document removal. The caller holds the lock and the transaction.
  private func removeLocked(_ key: String) throws {
    guard let db else { throw StoreError.open(0) }

    let statement = try prepared("DELETE FROM documents WHERE key = ?;")
    defer { reset(statement) }
    try checkBind(sqlite3_bind_text(statement, 1, key, -1, Self.transient))
    guard sqlite3_step(statement) == SQLITE_DONE else {
      throw StoreError.statement(sqlite3_errcode(db))
    }
  }

  /// The statement is stepped and its bindings cleared while the buffer lives.
  private func bindBlob(_ buffer: UnsafeRawBufferPointer, to statement: OpaquePointer, at index: Int32) throws {
    let status = buffer.isEmpty
      ? sqlite3_bind_zeroblob(statement, index, 0)
      : sqlite3_bind_blob64(statement, index, buffer.baseAddress, UInt64(buffer.count), nil)
    try checkBind(status)
  }

  private func checkBind(_ status: Int32) throws {
    guard status == SQLITE_OK else { throw StoreError.statement(status) }
  }

  /// Every use is inside the existing lock, including reset and clearing bound
  /// blobs, so no active statement or bound payload escapes to another caller.
  private func prepared(_ sql: String) throws -> OpaquePointer {
    if let statement = statements[sql] { return statement }
    guard let db else { throw StoreError.open(0) }
    var statement: OpaquePointer?
    guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
      throw StoreError.statement(sqlite3_errcode(db))
    }
    statements[sql] = statement
    return statement
  }

  private func reset(_ statement: OpaquePointer) {
    sqlite3_reset(statement)
    sqlite3_clear_bindings(statement)
  }

  private func exec(_ sql: String) throws {
    guard let db else { throw StoreError.open(0) }
    var error: UnsafeMutablePointer<CChar>?
    let status = sqlite3_exec(db, sql, nil, nil, &error)
    if let error { sqlite3_free(error) }
    guard status == SQLITE_OK else { throw StoreError.statement(status) }
  }

  /// SQLite copies the bound value immediately.
  private static let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
}

/// The small recovery copy of an in-progress recording. It lives in its own
/// file outside the protected SQLite store so a recording can still checkpoint
/// and be recovered while the device is locked, without lowering the
/// protection of the main record database or finalized recordings.
enum RecordingDraftStore {
  enum LoadOutcome {
    case absent
    case data(Data)
    case failed
  }

  private static let queue = DispatchQueue(label: "app.memora.recordingDraft")

  #if MEMORA_HOST_CHECKS
  /// Host checks use these boundary hooks to suspend or fail a draft write.
  nonisolated(unsafe) static var beforeAsyncWrite: (() async -> Void)?
  nonisolated(unsafe) static var afterAsyncWrite: (() async -> Void)?
  nonisolated(unsafe) static var asyncWriteCount = 0
  nonisolated(unsafe) static var failWrites = false
  nonisolated(unsafe) static var failRemovals = false
  #endif

  static var directoryURL: URL {
    #if MEMORA_HOST_CHECKS
    let environment = ProcessInfo.processInfo.environment
    if let override = environment["MEMORA_RECORDING_DRAFT_DIRECTORY"], !override.isEmpty {
      return URL(fileURLWithPath: override, isDirectory: true)
    }
    // Host checks run against temporary roots beside the audio inbox. Never
    // touch the developer's real Application Support directory there.
    if let inbox = environment["MEMORA_AUDIO_INBOX_DIRECTORY"], !inbox.isEmpty {
      return URL(fileURLWithPath: inbox, isDirectory: true)
        .deletingLastPathComponent()
        .appendingPathComponent("RecordingDraft", isDirectory: true)
    }
    #endif
    return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("MemoraRecordingDraft", isDirectory: true)
  }

  static var fileURL: URL { directoryURL.appendingPathComponent("draft.json") }

  static func load() -> LoadOutcome {
    queue.sync {
      let url = fileURL
      guard FileManager.default.fileExists(atPath: url.path) else { return .absent }
      do {
        return .data(try Data(contentsOf: url))
      } catch {
        return .failed
      }
    }
  }

  static func saveNow(_ data: Data) throws {
    #if MEMORA_HOST_CHECKS
    if failWrites { throw LocalStore.StoreError.filesystem }
    #endif
    try queue.sync { try writeLocked(data) }
    #if MEMORA_HOST_CHECKS
    asyncWriteCount += 1
    #endif
  }

  static func saveAsync(_ data: Data) async throws {
    #if MEMORA_HOST_CHECKS
    if let beforeAsyncWrite { await beforeAsyncWrite() }
    if failWrites { throw LocalStore.StoreError.filesystem }
    #endif
    try await withCheckedThrowingContinuation { continuation in
      queue.async {
        do {
          try writeLocked(data)
          continuation.resume()
        } catch {
          continuation.resume(throwing: error)
        }
      }
    }
    #if MEMORA_HOST_CHECKS
    asyncWriteCount += 1
    if let afterAsyncWrite { await afterAsyncWrite() }
    #endif
  }

  static func remove() throws {
    #if MEMORA_HOST_CHECKS
    if failRemovals { throw LocalStore.StoreError.filesystem }
    #endif
    try queue.sync { try removeLocked() }
  }

  /// Keeps unreadable bytes beside the draft instead of overwriting them.
  @discardableResult
  static func quarantine() -> Bool {
    queue.sync {
      let url = fileURL
      guard FileManager.default.fileExists(atPath: url.path) else { return false }
      let archive = directoryURL.appendingPathComponent("draft.unreadable.\(UUID().uuidString).json")
      do {
        try FileManager.default.moveItem(at: url, to: archive)
        return true
      } catch {
        return false
      }
    }
  }

  private static func writeLocked(_ data: Data) throws {
    let manager = FileManager.default
    let directory = directoryURL
    var isDirectory: ObjCBool = false
    if manager.fileExists(atPath: directory.path, isDirectory: &isDirectory) {
      guard isDirectory.boolValue else { throw LocalStore.StoreError.filesystem }
    } else {
      try manager.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    var folder = directory
    try? folder.setResourceValues(values)
    applyProtection(.completeUntilFirstUserAuthentication, to: directory)

    let url = fileURL
    try data.write(to: url, options: .atomic)
    applyProtection(.completeUntilFirstUserAuthentication, to: url)
    var fileValues = URLResourceValues()
    fileValues.isExcludedFromBackup = true
    var file = url
    try? file.setResourceValues(fileValues)
  }

  private static func removeLocked() throws {
    let url = fileURL
    guard FileManager.default.fileExists(atPath: url.path) else { return }
    try FileManager.default.removeItem(at: url)
  }

  private static func applyProtection(_ type: FileProtectionType, to url: URL) {
    #if os(iOS)
    try? FileManager.default.setAttributes([.protectionKey: type], ofItemAtPath: url.path)
    #endif
  }
}

/// Waits for protected files and Keychain items to become reachable again
/// instead of turning a locked device into a missing-key or missing-audio
/// failure. On the host and in the simulator this is always satisfied.
@MainActor
enum ProtectedDataGate {
  #if MEMORA_HOST_CHECKS
  nonisolated(unsafe) static var availabilityOverride: Bool?
  nonisolated(unsafe) static var waitHook: (@MainActor () async -> Void)?
  #endif

  static var isAvailable: Bool {
    #if MEMORA_HOST_CHECKS
    if let availabilityOverride { return availabilityOverride }
    #endif
    #if os(iOS)
    return UIApplication.shared.isProtectedDataAvailable
    #else
    return true
    #endif
  }

  /// Returns once the app can read complete-protected files and Keychain
  /// entries, or when the current task is cancelled.
  static func waitUntilAvailable() async {
    #if MEMORA_HOST_CHECKS
    if let waitHook {
      await waitHook()
      return
    }
    #endif
    #if os(iOS)
    while !UIApplication.shared.isProtectedDataAvailable, !Task.isCancelled {
      try? await Task.sleep(for: .milliseconds(200))
    }
    #endif
  }
}

