import Foundation
import Observation
import WatchConnectivity

/// Sends finished recordings to the paired iPhone with `transferFile` and waits
/// for the iPhone's "saved" acknowledgement before deleting anything.
@Observable
final class WatchTransferManager: NSObject, WCSessionDelegate {
  private(set) var isActivated = false
  private(set) var isReachable = false

  var ackHandler: ((UUID) -> Void)?
  var reachabilityHandler: ((Bool) -> Void)?
  var transferFinishedHandler: ((WatchFileMetadata, Error?) -> Void)?

  @ObservationIgnored private var pending: [(url: URL, metadata: [String: Any])] = []
  @ObservationIgnored private var retryAttempts: [String: Int] = [:]
  @ObservationIgnored private var session: WCSession? {
    WCSession.isSupported() ? WCSession.default : nil
  }

  override init() {
    super.init()
    guard let session else { return }
    session.delegate = self
    session.activate()
  }

  func enqueue(recording: WatchRecording, directory: URL) {
    guard recording.isComplete, !recording.parts.isEmpty else { return }
    let sortedParts = recording.parts.sorted { $0.index < $1.index }
    let count = sortedParts.count
    let outstanding = outstandingKeys()
    for (position, part) in sortedParts.enumerated() {
      let url = directory.appendingPathComponent(part.fileName)
      guard FileManager.default.fileExists(atPath: url.path) else { continue }
      let key = transferKey(recordingID: recording.id, partIndex: part.index)
      if outstanding.contains(key) { continue }
      if let deliveredAt = part.deliveredAt, Date().timeIntervalSince(deliveredAt) < 86_400 { continue }
      let metadata = WatchFileMetadata(
        recordingID: recording.id,
        partIndex: part.index,
        partCount: count,
        isFinal: position == count - 1,
        recordingStartedAt: recording.startedAt,
        partStartedAt: part.startedAt,
        duration: part.duration,
        title: recording.title
      )
      pending.append((url, metadata.dictionary))
    }
    flush()
  }

  private func flush() {
    guard let session, session.activationState == .activated, !pending.isEmpty else { return }
    let outstanding = outstandingKeys()
    let items = pending
    pending.removeAll()
    for item in items {
      let key = metadataKey(item.metadata)
      if let key, outstanding.contains(key) { continue }
      _ = session.transferFile(item.url, metadata: item.metadata)
    }
  }

  private func outstandingKeys() -> Set<String> {
    guard let session else { return [] }
    return Set(session.outstandingFileTransfers.compactMap { transfer in
      guard let metadata = transfer.file.metadata else { return nil }
      return metadataKey(metadata)
    })
  }

  private func metadataKey(_ dictionary: [String: Any]) -> String? {
    guard let metadata = WatchFileMetadata(dictionary: dictionary) else { return nil }
    return transferKey(recordingID: metadata.recordingID, partIndex: metadata.partIndex)
  }

  private func transferKey(recordingID: UUID, partIndex: Int) -> String {
    "\(recordingID.uuidString)-\(partIndex)"
  }

  private func handleAck(_ dictionary: [String: Any]) {
    guard let ack = WatchSavedAck(dictionary: dictionary) else { return }
    DispatchQueue.main.async { [weak self] in
      self?.ackHandler?(ack.recordingID)
    }
  }

  private func handleFileTransferFinished(_ fileTransfer: WCSessionFileTransfer, error: Error?) {
    let dictionary = fileTransfer.file.metadata ?? [:]
    let metadata = WatchFileMetadata(dictionary: dictionary)
    let key = metadata.map { transferKey(recordingID: $0.recordingID, partIndex: $0.partIndex) }
    if let error {
      if let key {
        let attempt = (retryAttempts[key] ?? 0) + 1
        retryAttempts[key] = attempt
        let delay = min(300, 5 * pow(2, Double(attempt - 1)))
        let url = fileTransfer.file.fileURL
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
          guard let self, FileManager.default.fileExists(atPath: url.path) else { return }
          if let session = self.session, session.activationState == .activated {
            let outstanding = self.outstandingKeys()
            if outstanding.contains(key) { return }
            _ = session.transferFile(url, metadata: dictionary)
          } else {
            self.pending.append((url, dictionary))
            self.flush()
          }
        }
      }
      if let metadata {
        DispatchQueue.main.async { [weak self] in
          self?.transferFinishedHandler?(metadata, error)
        }
      }
      return
    }
    if let key { retryAttempts[key] = nil }
    if let metadata {
      DispatchQueue.main.async { [weak self] in
        self?.transferFinishedHandler?(metadata, nil)
      }
    }
  }

  // MARK: - WCSessionDelegate

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    let activated = activationState == .activated
    let reachable = session.isReachable
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.isActivated = activated
      self.isReachable = reachable
      self.reachabilityHandler?(reachable)
      self.flush()
    }
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let reachable = session.isReachable
    DispatchQueue.main.async { [weak self] in
      self?.isReachable = reachable
      self?.reachabilityHandler?(reachable)
    }
  }

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
    handleAck(userInfo)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    handleAck(message)
  }

  func session(_ session: WCSession, didFinish fileTransfer: WCSessionFileTransfer, error: Error?) {
    DispatchQueue.main.async { [weak self] in
      self?.handleFileTransferFinished(fileTransfer, error: error)
    }
  }
}
