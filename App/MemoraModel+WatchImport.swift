import Foundation

extension MemoraModel {
  static var watchInboxDirectory: URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
    return base
      .appendingPathComponent("Memora", isDirectory: true)
      .appendingPathComponent("WatchInbox", isDirectory: true)
  }

  static var watchImportStateURL: URL {
    watchInboxDirectory.deletingLastPathComponent()
      .appendingPathComponent("WatchImportState.json")
  }

  static var watchPendingAcksURL: URL {
    watchInboxDirectory.deletingLastPathComponent()
      .appendingPathComponent("WatchPendingAcks.json")
  }

  /// Starts the WatchConnectivity receiver and the inbox coordinator once.
  func startWatchAudioImport() {
    guard watchAudioImportCoordinator == nil else { return }
    let coordinator = WatchAudioImportCoordinator(
      inboxDirectory: Self.watchInboxDirectory,
      processedFileURL: Self.watchImportStateURL
    )
    coordinator.model = self
    coordinator.stateChangeHandler = { [weak self] date, count in
      self?.watchLastReceivedAt = date
      self?.watchPendingImportCount = count
    }
    coordinator.ackSender = { [weak self] id in
      self?.watchConnectivity?.sendSavedAck(recordingID: id)
    }
    watchAudioImportCoordinator = coordinator

    let connectivity = PhoneWatchConnectivity(
      onReceiveFile: { [weak coordinator] url, metadata in
        coordinator?.receiveWatchAudioFile(at: url, metadata: metadata)
      },
      ackQueueFileURL: Self.watchPendingAcksURL
    )
    connectivity.onCompanionStateChange = { [weak self] availability in
      self?.watchCompanionAvailability = availability
    }
    watchConnectivity = connectivity
    watchLastReceivedAt = coordinator.lastReceivedAt
    watchPendingImportCount = coordinator.pendingCount
  }

  /// Retries recordings waiting in the Watch inbox. Called on launch, when the
  /// app becomes active or unlocks, and when an iPhone recording ends.
  func processPendingWatchAudioImports() async {
    startWatchAudioImport()
    guard let coordinator = watchAudioImportCoordinator else { return }
    await coordinator.processPendingImports(in: self)
    watchLastReceivedAt = coordinator.lastReceivedAt
    watchPendingImportCount = coordinator.pendingCount
  }

  func refreshWatchPendingImports() {
    watchAudioImportCoordinator?.refreshPending()
    if let coordinator = watchAudioImportCoordinator {
      watchLastReceivedAt = coordinator.lastReceivedAt
      watchPendingImportCount = coordinator.pendingCount
    }
  }

  #if DEBUG
  /// Debug-only simulator/device entry: pass a chosen audio file as if it
  /// arrived from the Watch, through the same receive function.
  func receiveWatchAudioForTesting(fileURL: URL, metadata: WatchFileMetadata) {
    startWatchAudioImport()
    watchAudioImportCoordinator?.receiveWatchAudioFile(at: fileURL, metadata: metadata)
  }
  #endif
}
