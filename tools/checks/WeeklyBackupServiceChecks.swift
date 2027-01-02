import Foundation

@main
@MainActor
enum WeeklyBackupServiceChecks {
  static func main() async throws {
    let fm = FileManager.default
    let defaults = UserDefaults.standard
    let account = BackupPreferences.weeklyPasswordAccount
    let marker = BackupPreferences.weeklyPasswordConfiguredKey
    let keys = [BackupPreferences.lastExportedAtKey, BackupPreferences.lastAutoExportAtKey,
                BackupPreferences.lastAutoExportErrorKey, BackupPreferences.lastAutoExportFailureAtKey,
                BackupPreferences.weeklyEnabledKey, BackupPreferences.weeklyBookmarkKey,
                BackupPreferences.weeklyFolderNameKey, marker]
    for key in keys { defaults.removeObject(forKey: key) }
    KeychainStore.reset()
    let ledgerRoot = fm.temporaryDirectory.appendingPathComponent("weekly-ledger-" + UUID().uuidString)
    try fm.createDirectory(at: ledgerRoot, withIntermediateDirectories: true)
    let ledgerStore = LocalStore(fileURL: ledgerRoot.appendingPathComponent("ledger.sqlite"))
    try ledgerStore.prepare()
    let previousLedger = WeeklyBackupLedger.store
    WeeklyBackupLedger.store = ledgerStore
    defer {
      for key in keys { defaults.removeObject(forKey: key) }
      KeychainStore.reset()
      WeeklyBackupLedger.store = previousLedger
      try? fm.removeItem(at: ledgerRoot)
    }

    // Password marker: explicit save sets it, pre-marker Keychain passwords are
    // adopted only after the Keychain confirms them, deletion is the only clear,
    // and marker-only state is reported as missing rather than unset.
    precondition(WeeklyBackupService.passwordState() == .unset)
    KeychainStore.storage[account] = "legacy-password"
    precondition(WeeklyBackupService.passwordState() == .available("legacy-password"))
    precondition(defaults.bool(forKey: marker), "existing Keychain password must adopt the marker")
    precondition(WeeklyBackupService.savePassword("new-password-1"))
    precondition(defaults.bool(forKey: marker) && KeychainStore.storage[account] == "new-password-1")
    precondition(!WeeklyBackupService.savePassword("short"))
    precondition(defaults.bool(forKey: marker) && KeychainStore.storage[account] == "new-password-1")
    precondition(WeeklyBackupService.savePassword(nil))
    precondition(!defaults.bool(forKey: marker) && KeychainStore.storage[account] == nil)
    defaults.set(true, forKey: marker)
    precondition(WeeklyBackupService.passwordState() == .missing)
    KeychainStore.unavailable = true
    precondition(WeeklyBackupService.passwordState() == .unreadable)
    KeychainStore.unavailable = false
    defaults.removeObject(forKey: marker)

    let root = fm.temporaryDirectory.appendingPathComponent("weekly-service-" + UUID().uuidString)
    defer { try? fm.removeItem(at: root) }
    let folder = root.appendingPathComponent("destination", isDirectory: true)
    try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    func makePackage() throws -> URL {
      let package = root.appendingPathComponent("package-" + UUID().uuidString, isDirectory: true)
      try fm.createDirectory(at: package, withIntermediateDirectories: true)
      try Data("manifest".utf8).write(to: package.appendingPathComponent("manifest.json"))
      return package
    }
    try WeeklyBackupService.saveBookmark(for: folder)
    defaults.set(true, forKey: BackupPreferences.weeklyEnabledKey)

    func clearRunState() {
      defaults.removeObject(forKey: BackupPreferences.lastAutoExportAtKey)
      defaults.removeObject(forKey: BackupPreferences.lastAutoExportErrorKey)
      defaults.removeObject(forKey: BackupPreferences.lastAutoExportFailureAtKey)
      defaults.removeObject(forKey: BackupPreferences.lastExportedAtKey)
    }
    func backupNames() throws -> [String] {
      try fm.contentsOfDirectory(atPath: folder.path).sorted()
    }
    func seedThreeBackups() throws {
      for name in try backupNames() { try fm.removeItem(at: folder.appendingPathComponent(name)) }
      for index in 0..<3 {
        let url = folder.appendingPathComponent("Memora-Backup-2026010\(index)-000000", isDirectory: true)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        try Data("old".utf8).write(to: url.appendingPathComponent("manifest.json"))
        try fm.setAttributes([.modificationDate: Date.now.addingTimeInterval(Double(index) * 60)], ofItemAtPath: url.path)
      }
      try Data("keep".utf8).write(to: folder.appendingPathComponent("notes.txt"))
    }

    // An empty store never exports, prunes, or updates the last export time.
    try seedThreeBackups()
    let emptyBefore = try backupNames()
    let emptyModel = MemoraModel(isEmpty: true)
    emptyModel.makeBackupPackageHandler = { _ in
      preconditionFailure("Empty store must not create a backup package")
    }
    clearRunState()
    let emptyResult = await WeeklyBackupService.exportIfDue(model: emptyModel, force: true)
    precondition(emptyResult, "empty store run should finish without an export error")
    let emptyAfter = try backupNames()
    precondition(emptyAfter == emptyBefore, "empty store changed existing backups")
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey) == nil)
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastExportedAtKey) == nil)

    // Marker-only password state must stop before creating any unencrypted file.
    try seedThreeBackups()
    let markerBefore = try backupNames()
    defaults.set(true, forKey: marker)
    let missingModel = MemoraModel(isEmpty: false)
    missingModel.makeBackupPackageHandler = { _ in
      preconditionFailure("Missing Keychain password must not create a package")
    }
    clearRunState()
    let missingResult = await WeeklyBackupService.exportIfDue(model: missingModel, force: true)
    precondition(!missingResult)
    let markerAfter = try backupNames()
    precondition(markerAfter == markerBefore, "marker-only state wrote into the destination")
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey) == nil)
    let error = defaults.string(forKey: BackupPreferences.lastAutoExportErrorKey) ?? ""
    precondition(error.contains("パスワードを設定し直してください"), "missing-password guidance was not shown: \(error)")
    defaults.removeObject(forKey: marker)
    clearRunState()

    // With a saved password the export passes it to the package builder.
    precondition(WeeklyBackupService.savePassword("weekly-pass-123"))
    try seedThreeBackups()
    var receivedPassword: String?
    let workingModel = MemoraModel(isEmpty: false)
    workingModel.makeBackupPackageHandler = { password in
      receivedPassword = password
      return try makePackage()
    }
    clearRunState()
    let exportResult = await WeeklyBackupService.exportIfDue(model: workingModel, force: true)
    precondition(exportResult)
    precondition(receivedPassword == "weekly-pass-123")
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey) != nil)
    let exported = try backupNames()
    precondition(exported.filter { $0.hasPrefix(WeeklyBackupFiles.prefix) }.count == 4,
                 "unrecorded backups must remain alongside the new recorded backup")
    precondition(exported.contains("notes.txt"))

    // Four exports into a folder with three backups from another iPhone keep
    // all three foreign backups while retaining only the newest three of ours.
    try ledgerStore.remove(WeeklyBackupLedger.storeKey)
    try seedThreeBackups()
    let foreign = try backupNames().filter { $0.hasPrefix(WeeklyBackupFiles.prefix) }
    precondition(foreign.count == 3)
    for _ in 0..<4 {
      clearRunState()
      let result = await WeeklyBackupService.exportIfDue(model: workingModel, force: true)
      precondition(result)
    }
    let afterFour = try backupNames()
    for name in foreign {
      precondition(afterFour.contains(name), "foreign backup \(name) was removed")
    }
    let own = afterFour.filter { $0.hasPrefix(WeeklyBackupFiles.prefix) && !foreign.contains($0) }
    precondition(own.count == 3, "this iPhone should retain exactly three recorded backups")

    // A lock failure must show the lock guidance and must not start the
    // one-hour failure backoff; the next app open retries immediately without
    // changing existing backups.
    precondition(WeeklyBackupService.savePassword(nil))
    try seedThreeBackups()
    let lockBefore = try backupNames()
    clearRunState()
    ProtectedDataGate.availabilityOverride = true
    let lockModel = MemoraModel(isEmpty: false)
    lockModel.makeBackupPackageHandler = { _ in
      ProtectedDataGate.availabilityOverride = false
      throw NSError(domain: NSCocoaErrorDomain, code: NSFileReadNoPermissionError)
    }
    let lockResult = await WeeklyBackupService.exportIfDue(model: lockModel, force: true)
    precondition(!lockResult)
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastAutoExportFailureAtKey) == nil,
                 "lock failure must not wait for the one-hour retry interval")
    precondition((defaults.string(forKey: BackupPreferences.lastAutoExportErrorKey) ?? "")
                 == BackupLockFailure.message)
    let lockAfter = try backupNames()
    precondition(lockAfter == lockBefore, "lock failure changed existing backups")
    ProtectedDataGate.availabilityOverride = true
    var retriedAfterLock = false
    let retryModel = MemoraModel(isEmpty: false)
    retryModel.makeBackupPackageHandler = { _ in
      retriedAfterLock = true
      return try makePackage()
    }
    let retryResult = await WeeklyBackupService.exportIfDue(model: retryModel, force: false)
    precondition(retryResult, "next app open should retry immediately after a lock failure")
    precondition(retriedAfterLock)
    ProtectedDataGate.availabilityOverride = nil
    clearRunState()

    // Expiration cancels the active export before any destination file appears.
    precondition(WeeklyBackupService.savePassword(nil))
    try seedThreeBackups()
    let expirationBefore = try backupNames()
    let gate = ExportGate()
    let expiringModel = MemoraModel(isEmpty: false)
    expiringModel.makeBackupPackageHandler = { _ in
      await gate.wait()
      try Task.checkCancellation()
      return try makePackage()
    }
    clearRunState()
    let exportTask = Task { await WeeklyBackupService.exportIfDue(model: expiringModel, force: true) }
    await gate.entered()
    WeeklyBackupService.cancelActiveExport()
    gate.resume()
    let expiringResult = await exportTask.value
    precondition(!expiringResult, "expired export reported success")
    let expirationAfter = try backupNames()
    precondition(expirationAfter == expirationBefore, "expired export changed completed backups")
    precondition(BackupPreferences.date(forKey: BackupPreferences.lastAutoExportAtKey) == nil)
    precondition((defaults.string(forKey: BackupPreferences.lastAutoExportErrorKey) ?? "").isEmpty)

    // Completion runs exactly once when normal completion races expiration.
    let completion = BackgroundTaskCompletion()
    var calls = 0
    completion.finish(true) { _ in calls += 1 }
    completion.finish(false) { _ in calls += 1 }
    precondition(calls == 1, "background task completion was not one-shot")

    print("WeeklyBackupServiceChecks: PASS; password marker/adoption/missing state, empty store preserves three backups, marker-only creates no plaintext file, password export, expiration cancels active export, one-shot task completion")
  }
}

@MainActor private final class ExportGate {
  private var continuation: CheckedContinuation<Void, Never>?
  func wait() async { await withCheckedContinuation { continuation = $0 } }
  func entered() async {
    for _ in 0..<10_000 {
      if continuation != nil { return }
      await Task.yield()
    }
    preconditionFailure("Export did not start")
  }
  func resume() { continuation?.resume(); continuation = nil }
}

// Minimal host-side stand-ins for the device services used by the production
// service file; the scheduling, marker, empty-store, password and cancellation
// logic itself is production code.
@MainActor final class MemoraModel {
  var isEmpty: Bool
  var makeBackupPackageHandler: (String?) async throws -> URL
  init(isEmpty: Bool) {
    self.isEmpty = isEmpty
    self.makeBackupPackageHandler = { _ in preconditionFailure("No package handler") }
  }
  func makeBackupPackage(password: String?) async throws -> URL {
    try await makeBackupPackageHandler(password)
  }
}

enum KeychainStore {
  enum ReadOutcome { case absent, value(String), unavailable }
  nonisolated(unsafe) static var storage: [String: String] = [:]
  nonisolated(unsafe) static var unavailable = false
  static func reset() { storage = [:]; unavailable = false }
  static func readOutcome(forKey key: String) -> ReadOutcome {
    if unavailable { return .unavailable }
    if let value = storage[key] { return .value(value) }
    return .absent
  }
  @discardableResult
  static func set(_ value: String?, forKey key: String) -> Bool {
    if let value, !value.isEmpty { storage[key] = value } else { storage.removeValue(forKey: key) }
    return true
  }
}

enum BackupPackage {
  static let encryptedFileName = "backup.memoraenc"
  static let manifestName = "manifest.json"
  static let knowledgeName = "knowledge.json"
  static let mediaFolderName = "media"
  enum BackupError: LocalizedError, Equatable {
    case unreadable, emptyPassword, passwordRequired, incorrectPasswordOrCorrupt
    case noRecords, passwordUnavailable, passwordMissing
    var errorDescription: String? {
      switch self {
      case .noRecords: "書き出せる記録がありません。"
      case .passwordUnavailable: "自動バックアップのパスワードを読み取れませんでした。"
      case .passwordMissing: "自動バックアップのパスワードが見つかりません。設定画面でパスワードを設定し直してください。"
      case .unreadable: "読み込めませんでした。"
      case .emptyPassword: "パスワードを入力してください。"
      case .passwordRequired: "パスワードを入力してください。"
      case .incorrectPasswordOrCorrupt: "パスワードが違うか、バックアップが壊れています。"
      }
    }
  }
}

enum MediaFiles {
  static func isPlainName(_ name: String) -> Bool {
    !name.isEmpty && name != "." && name != ".." && !name.contains("/") && !name.contains("\\") && !name.contains("\0")
  }
}

final class BGAppRefreshTaskRequest {
  init(identifier: String) {}
  var earliestBeginDate: Date?
}

final class BGTaskScheduler {
  static let shared = BGTaskScheduler()
  private(set) var submitted: [BGAppRefreshTaskRequest] = []
  private(set) var cancelled: [String] = []
  func cancel(taskRequestWithIdentifier identifier: String) { cancelled.append(identifier) }
  func submit(_ request: BGAppRefreshTaskRequest) throws { submitted.append(request) }
}
