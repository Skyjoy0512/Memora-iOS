import Foundation

/// Applies complete file protection and backup exclusion to the attachment,
/// share-inbox, document-inbox and workspace folders that already exist. A
/// failed pass never deletes anything and leaves the marker unset so the next
/// launch retries.
enum ProtectedFileMigration {
  static let markerKey = "memora.fileProtection.v1.applied"

  static var defaultDirectories: [URL] {
    var values: [URL] = [AIAttachmentFiles.directory, ProjectSourceFiles.directory]
    if let shareInbox = ShareInboxConfiguration.root { values.append(shareInbox) }
    values.append(AudioInbox.directory)
    return values
  }

  static func runIfNeeded(defaults: UserDefaults = .standard, directories: [URL]? = nil) {
    guard !defaults.bool(forKey: markerKey) else { return }
    let manager = FileManager.default
    var succeeded = true
    for directory in directories ?? defaultDirectories {
      do {
        try manager.createDirectory(at: directory, withIntermediateDirectories: true)
      } catch {
        succeeded = false
        continue
      }
      if !ShareInboxProtection.applyExisting(directory) { succeeded = false }
    }
    if succeeded { defaults.set(true, forKey: markerKey) }
  }
}
