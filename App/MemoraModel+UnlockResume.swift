import Foundation

extension MemoraModel {
  /// Continues work that waited for protected files and Keychain entries.
  /// Nothing fails as a missing key or missing recording while locked.
  func resumeAfterProtectedDataAvailable() async {
    guard ProtectedDataGate.isAvailable, !isRestoring, !isStoreProtected else { return }
    CloudTranscriptionRetirement.migrate()
    ProtectedFileMigration.runIfNeeded()
    if hasUnsavedRecording, isAwaitingUnlockToSaveRecording {
      await retrySavingRecording()
    }
    if !lockedDeferredTranscriptionIDs.isEmpty {
      let deferred = lockedDeferredTranscriptionIDs
      let options = lockedDeferredTranscriptionOptions
      lockedDeferredTranscriptionIDs.removeAll()
      lockedDeferredTranscriptionOptions = [:]
      for id in deferred where meeting(id: id) != nil && !processing.isActive(id) {
        startTranscription(id, automaticallySummarize: options[id] ?? false)
      }
    }
    resumePendingSummariesIfNeeded()
  }
}
