import Foundation

extension MemoraModel {
  /// Continues work that waited for protected files and Keychain entries.
  /// Nothing fails as a missing key or missing recording while locked.
  func resumeAfterProtectedDataAvailable() async {
    guard ProtectedDataGate.isAvailable, !isRestoring, !isStoreProtected else { return }
    if hasUnsavedRecording, isAwaitingUnlockToSaveRecording {
      await retrySavingRecording()
    }
    if !lockedDeferredTranscriptionIDs.isEmpty {
      let deferred = lockedDeferredTranscriptionIDs
      let options = lockedDeferredTranscriptionOptions
      lockedDeferredTranscriptionIDs.removeAll()
      lockedDeferredTranscriptionOptions = [:]
      for id in deferred where meeting(id: id) != nil && !processing.isActive(id) {
        let option = options[id] ?? (onDeviceOnly: false, automaticallySummarize: false)
        startTranscription(id, onDeviceOnly: option.onDeviceOnly,
                           automaticallySummarize: option.automaticallySummarize)
      }
    }
    resumePendingSummariesIfNeeded()
  }
}
