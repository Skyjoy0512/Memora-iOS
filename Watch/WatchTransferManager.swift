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

  @ObservationIgnored private var pending: [(url: URL, metadata: [String: Any])] = []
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
    for (position, part) in sortedParts.enumerated() {
      let url = directory.appendingPathComponent(part.fileName)
      guard FileManager.default.fileExists(atPath: url.path) else { continue }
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
    let items = pending
    pending.removeAll()
    for item in items {
      _ = session.transferFile(item.url, metadata: item.metadata)
    }
  }

  private func handleAck(_ dictionary: [String: Any]) {
    guard let ack = WatchSavedAck(dictionary: dictionary) else { return }
    DispatchQueue.main.async { [weak self] in
      self?.ackHandler?(ack.recordingID)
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
    // Delivery only means the file reached the iPhone. The audio is removed
    // after `didReceiveUserInfo` delivers the saved acknowledgement.
  }
}
