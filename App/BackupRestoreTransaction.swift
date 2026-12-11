import Foundation

/// Files remain reversible until the caller commits every record in one store transaction.
enum BackupRestoreTransaction {
  /// The package's derived knowledge is read and handed to the commit together
  /// with the records, so both land in one transaction.
  @MainActor
  static func restore(from package: URL,
                      commit: (BackupPackage.Manifest, KnowledgeSnapshot) throws -> Void) async throws {
    try Task.checkCancellation()
    let preparation = Task.detached(priority: .userInitiated) {
      let manifest = try BackupPackage.read(from: package)
      let media = try BackupPackage.install(mediaFrom: package, manifest: manifest)
      do {
        let workspace = try ProjectWorkspaceBackup.install(manifest.projectSources ?? [], from: package,
          additionalNames: manifest.additionalWorkspaceFiles)
        do {
          let knowledge = try BackupPackage.readKnowledge(from: package)
          return (manifest, media, workspace, knowledge)
        } catch {
          // A package whose knowledge cannot be read is not partially restored.
          ProjectWorkspaceBackup.remove(workspace)
          throw error
        }
      } catch {
        BackupPackage.removeInstalledMedia(media)
        throw error
      }
    }
    let (manifest, media, workspace, knowledge) = try await withTaskCancellationHandler {
      try await preparation.value
    } onCancel: {
      preparation.cancel()
    }
    var committed = false
    defer {
      if !committed {
        BackupPackage.removeInstalledMedia(media)
        ProjectWorkspaceBackup.remove(workspace)
      }
    }
    try Task.checkCancellation()
    try commit(manifest, knowledge)
    committed = true
  }

  /// Packages and callers that only need the records keep their old shape.
  @MainActor
  static func restore(from package: URL, commit: (BackupPackage.Manifest) throws -> Void) async throws {
    try await restore(from: package) { manifest, _ in try commit(manifest) }
  }
}
