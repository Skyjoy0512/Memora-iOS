import Foundation
import WatchConnectivity

/// Receives audio files from the paired Watch. The delegate hands the system
/// file URL and its metadata to the shared receive function, which moves the
/// file into the dedicated Watch inbox before this callback returns.
final class PhoneWatchConnectivity: NSObject, WCSessionDelegate {
  private let onReceiveFile: (URL, WatchFileMetadata) -> Void
  private let ackQueue: WatchSavedAckQueue
  var onReachabilityChange: ((Bool) -> Void)?
  var onCompanionStateChange: ((WatchCompanionAvailability) -> Void)?

  private var session: WCSession? {
    WCSession.isSupported() ? WCSession.default : nil
  }

  init(
    onReceiveFile: @escaping (URL, WatchFileMetadata) -> Void,
    ackQueueFileURL: URL
  ) {
    self.onReceiveFile = onReceiveFile
    self.ackQueue = WatchSavedAckQueue(fileURL: ackQueueFileURL)
    super.init()
    guard let session else {
      DispatchQueue.main.async { [weak self] in
        self?.onCompanionStateChange?(.unavailable)
      }
      return
    }
    // Connect the receive handler before activating so no early callback is lost.
    session.delegate = self
    session.activate()
  }

  var isReachable: Bool {
    session?.isReachable ?? false
  }

  func sendSavedAck(recordingID: UUID) {
    ackQueue.enqueue(recordingID: recordingID)
    flushPendingAcks()
  }

  private func flushPendingAcks() {
    guard let session, session.activationState == .activated else { return }
    ackQueue.flush { recordingID in
      let ack = WatchSavedAck(recordingID: recordingID)
      let payload = ack.dictionary
      #if DEBUG
      print("WATCH_DEBUG ack-send id=\(recordingID.uuidString) payload=\(payload)")
      if let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
        let logURL = documents.appendingPathComponent("WatchDebugAck.log")
        let previous = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        let line = "\(recordingID.uuidString) \(payload)\n"
        try? (previous + line).write(to: logURL, atomically: true, encoding: .utf8)
      }
      #endif
      session.transferUserInfo(payload)
    }
  }

  private func publishState(for session: WCSession) {
    let availability: WatchCompanionAvailability
    if !session.isPaired {
      availability = .notPaired
    } else if !session.isWatchAppInstalled {
      availability = .notInstalled
    } else {
      availability = .ready
    }
    let reachable = session.isReachable
    DispatchQueue.main.async { [weak self] in
      self?.onReachabilityChange?(reachable)
      self?.onCompanionStateChange?(availability)
    }
  }

  // MARK: - WCSessionDelegate

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    if activationState == .activated {
      flushPendingAcks()
    }
    publishState(for: session)
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    publishState(for: session)
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    publishState(for: session)
  }

  func session(_ session: WCSession, didReceive file: WCSessionFile) {
    guard let dictionary = file.metadata,
          let metadata = WatchFileMetadata(dictionary: dictionary)
    else { return }
    onReceiveFile(file.fileURL, metadata)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {}

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {}
}
