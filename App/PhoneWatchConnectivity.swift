import Foundation
import WatchConnectivity

/// Receives audio files from the paired Watch. The delegate hands the system
/// file URL and its metadata to the shared receive function, which moves the
/// file into the dedicated Watch inbox before this callback returns.
final class PhoneWatchConnectivity: NSObject, WCSessionDelegate {
  var onReceiveFile: ((URL, WatchFileMetadata) -> Void)?
  var onReachabilityChange: ((Bool) -> Void)?

  private var session: WCSession? {
    WCSession.isSupported() ? WCSession.default : nil
  }

  override init() {
    super.init()
    guard let session else { return }
    session.delegate = self
    session.activate()
  }

  var isReachable: Bool {
    session?.isReachable ?? false
  }

  func sendSavedAck(recordingID: UUID) {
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
    guard let session, session.activationState == .activated else { return }
    session.transferUserInfo(payload)
  }

  // MARK: - WCSessionDelegate

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    let reachable = session.isReachable
    DispatchQueue.main.async { [weak self] in
      self?.onReachabilityChange?(reachable)
    }
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    session.activate()
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    let reachable = session.isReachable
    DispatchQueue.main.async { [weak self] in
      self?.onReachabilityChange?(reachable)
    }
  }

  func session(_ session: WCSession, didReceive file: WCSessionFile) {
    guard let dictionary = file.metadata,
          let metadata = WatchFileMetadata(dictionary: dictionary)
    else { return }
    onReceiveFile?(file.fileURL, metadata)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {}

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {}
}
