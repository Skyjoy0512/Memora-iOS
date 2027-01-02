import Foundation

@main
struct ProtectedStorageChecks {
  static func main() async throws {
    let fm = FileManager.default
    let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    let attachments = root.appendingPathComponent("AIAttachments", isDirectory: true)
    let shareInbox = root.appendingPathComponent("ShareInbox", isDirectory: true)
    let documentInbox = URL(fileURLWithPath: ProcessInfo.processInfo.environment["MEMORA_AUDIO_INBOX_DIRECTORY"]!, isDirectory: true)
    let workspace = root.appendingPathComponent("WorkspaceFiles", isDirectory: true)
    for folder in [attachments, shareInbox, documentInbox, workspace] {
      try fm.createDirectory(at: folder, withIntermediateDirectories: true)
    }
    let existing: [(URL, Data)] = [
      (attachments.appendingPathComponent("existing.pdf"), Data("ATTACHMENT".utf8)),
      (shareInbox.appendingPathComponent("existing.txt"), Data("SHARE".utf8)),
      (documentInbox.appendingPathComponent("existing.m4a"), Data("INBOX".utf8)),
      (workspace.appendingPathComponent("existing.docx"), Data("WORKSPACE".utf8))
    ]
    for (url, data) in existing { try data.write(to: url) }

    let suite = "MemoraProtectedStorageChecks-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    ProtectedFileMigration.runIfNeeded(defaults: defaults,
      directories: [attachments, shareInbox, documentInbox, workspace])
    for folder in [attachments, shareInbox, documentInbox, workspace] {
      precondition(defaults.bool(forKey: ProtectedFileMigration.markerKey(for: folder)),
                   "successful protection pass must set each folder's migration marker")
    }
    for folder in [attachments, shareInbox, documentInbox, workspace] {
      requireComplete(folder, "\(folder.lastPathComponent) folder")
      requireExcluded(folder, "\(folder.lastPathComponent) folder")
    }
    for (url, data) in existing {
      requireComplete(url, url.lastPathComponent)
      requireExcluded(url, url.lastPathComponent)
      let current = try Data(contentsOf: url)
      precondition(current == data, "existing file bytes changed")
    }

    // A failed pass leaves the marker unset and never deletes the blocking file.
    let failedSuite = "MemoraProtectedStorageFailedChecks-\(UUID().uuidString)"
    let failedDefaults = UserDefaults(suiteName: failedSuite)!
    defer { failedDefaults.removePersistentDomain(forName: failedSuite) }
    let blocked = root.appendingPathComponent("blocked", isDirectory: true)
    try Data("BLOCKING_FILE".utf8).write(to: blocked)
    let retryFolder = root.appendingPathComponent("retry", isDirectory: true)
    try fm.createDirectory(at: retryFolder, withIntermediateDirectories: true)
    let retryFile = retryFolder.appendingPathComponent("retry.txt")
    try Data("RETRY".utf8).write(to: retryFile)
    ProtectedFileMigration.runIfNeeded(defaults: failedDefaults, directories: [blocked, retryFolder])
    precondition(!failedDefaults.bool(forKey: ProtectedFileMigration.markerKey(for: blocked)),
                 "failed folder must retry on the next launch")
    precondition(failedDefaults.bool(forKey: ProtectedFileMigration.markerKey(for: retryFolder)),
                 "successful folder must keep its own completion marker")
    let blockingBytes = try Data(contentsOf: blocked)
    precondition(blockingBytes == Data("BLOCKING_FILE".utf8),
                 "failed pass must not delete the blocking file")
    try fm.removeItem(at: blocked)
    try fm.createDirectory(at: blocked, withIntermediateDirectories: true)
    ProtectedFileMigration.runIfNeeded(defaults: failedDefaults, directories: [blocked, retryFolder])
    precondition(failedDefaults.bool(forKey: ProtectedFileMigration.markerKey(for: blocked)),
                 "retry after a failed pass must succeed")
    precondition(failedDefaults.bool(forKey: ProtectedFileMigration.markerKey(for: retryFolder)),
                 "successful folder marker must remain set")
    requireComplete(retryFile, "retried file")
    requireExcluded(retryFolder, "retried folder")

    // ProjectSourceFiles applies the same protection to WorkspaceFiles and
    // AIAttachments writes.
    let actorRoot = root.appendingPathComponent("ActorFiles", isDirectory: true)
    let store = ProjectSourceFiles(directory: actorRoot)
    let written = try await store.write(Data("ACTOR".utf8), extension: "txt")
    let writtenURL = ProjectSourceFiles.resolve(written, in: actorRoot)!
    requireComplete(actorRoot, "WorkspaceFiles folder")
    requireExcluded(actorRoot, "WorkspaceFiles folder")
    requireComplete(writtenURL, "written workspace file")
    let source = root.appendingPathComponent("source.txt")
    try Data("SOURCE".utf8).write(to: source)
    let receipt = try await store.copy(source)
    let copiedURL = ProjectSourceFiles.resolve(receipt.reference, in: actorRoot)!
    requireComplete(copiedURL, "copied workspace file")
    let copiedBytes = try Data(contentsOf: copiedURL)
    precondition(copiedBytes == Data("SOURCE".utf8))

    // The document Inbox keeps its own incoming protection.
    let incoming = documentInbox.appendingPathComponent("incoming.m4a")
    try Data("INCOMING".utf8).write(to: incoming)
    AudioInbox.protectIncomingFile(incoming)
    requireComplete(incoming, "incoming Inbox file")
    requireExcluded(documentInbox, "Inbox folder")
    precondition(AudioInbox.protectExisting(), "Inbox protection pass")
    requireComplete(documentInbox, "Inbox folder")
    requireExcluded(documentInbox, "Inbox folder")

    print("ProtectedStorageChecks: passed (AIAttachments, ShareInbox, Documents/Inbox and WorkspaceFiles protection and backup exclusion, failed-pass retry without deletion, incoming file and ProjectSourceFiles protection)")
  }

  static func requireComplete(_ url: URL, _ label: String) {
    let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
    let protection = attributes?[.protectionKey]
    precondition(protection as? String == FileProtectionType.complete.rawValue
      || protection as? FileProtectionType == .complete,
      "\(label) must be complete protected: \(String(describing: protection))")
  }

  static func requireExcluded(_ url: URL, _ label: String) {
    let values = try? url.resourceValues(forKeys: [.isExcludedFromBackupKey])
    precondition(values?.isExcludedFromBackup == true, "\(label) must be excluded from backup")
  }


}
