import Foundation

/// Applies complete file protection and backup exclusion to the attachment,
/// share-inbox, document-inbox and workspace folders that already exist. A
/// failed pass never deletes anything and leaves the marker unset so the next
/// launch retries.
enum ProtectedFileMigration {
  static var defaultDirectories: [URL] {
    var values: [URL] = [AIAttachmentFiles.directory, ProjectSourceFiles.directory]
    if let shareInbox = ShareInboxConfiguration.root { values.append(shareInbox) }
    values.append(AudioInbox.directory)
    return values
  }

  /// Each folder has its own completion marker, so one failed folder does not
  /// make the successful folders repeat on every launch.
  static func markerKey(for directory: URL) -> String {
    "memora.fileProtection.v1.applied." + directory.standardizedFileURL.path
  }

  static func runIfNeeded(defaults: UserDefaults = .standard, directories: [URL]? = nil) {
    let manager = FileManager.default
    for directory in directories ?? defaultDirectories {
      let key = markerKey(for: directory)
      let pendingRetry = ShareInboxProtection.hasPendingRetry(directory)
      if defaults.bool(forKey: key) && !pendingRetry { continue }
      do {
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
      } catch {
        continue
      }
      if ShareInboxProtection.applyExisting(directory) {
        ShareInboxProtection.clearPendingRetry(directory)
        defaults.set(true, forKey: key)
      }
    }
  }
}
