import Foundation
#if canImport(WatchConnectivity)
import WatchConnectivity
#endif

/// Minimal session surface used by PhoneWatchConnectivity. Production uses
/// WCSession through the adapter below; host checks substitute a fake.
protocol PhoneWatchSession: AnyObject {
  var isReachable: Bool { get }
  var isPaired: Bool { get }
  var isWatchAppInstalled: Bool { get }
  var isActivated: Bool { get }
  func activate()
  func transferUserInfo(_ payload: [String: Any])
}

/// Receives audio files from the paired Watch. The delegate hands the system
/// file URL and its metadata to the shared receive function, which moves the
/// file into the dedicated Watch inbox before this callback returns.
final class PhoneWatchConnectivity {
  private let onReceiveFile: (URL, WatchFileMetadata) -> Void
  private let ackQueue: WatchSavedAckQueue
  private let session: (any PhoneWatchSession)?
  var onReachabilityChange: ((Bool) -> Void)?
  var onCompanionStateChange: ((WatchCompanionAvailability) -> Void)?

  convenience init(
    onReceiveFile: @escaping (URL, WatchFileMetadata) -> Void,
    ackQueueFileURL: URL
  ) {
    #if canImport(WatchConnectivity)
    if WCSession.isSupported() {
      let adapter = PhoneWatchWCSessionAdapter()
      self.init(
        onReceiveFile: onReceiveFile,
        ackQueueFileURL: ackQueueFileURL,
        session: adapter,
        activateSession: false
      )
      // Connect the receive handler before activating so no early callback is lost.
      adapter.connect(self)
      adapter.activate()
      return
    }
    #endif
    self.init(onReceiveFile: onReceiveFile, ackQueueFileURL: ackQueueFileURL, session: nil)
  }

  init(
    onReceiveFile: @escaping (URL, WatchFileMetadata) -> Void,
    ackQueueFileURL: URL,
    session: (any PhoneWatchSession)?,
    activateSession: Bool = true
  ) {
    self.onReceiveFile = onReceiveFile
    self.ackQueue = WatchSavedAckQueue(fileURL: ackQueueFileURL)
    self.session = session
    guard let session else {
      DispatchQueue.main.async { [weak self] in
        self?.onCompanionStateChange?(.unavailable)
      }
      return
    }
    if activateSession {
      session.activate()
    }
  }

  var isReachable: Bool {
    session?.isReachable ?? false
  }

  func sendSavedAck(recordingID: UUID) {
    ackQueue.enqueue(recordingID: recordingID)
    flushPendingAcks()
  }

  private func flushPendingAcks() {
    guard let session, session.isActivated else { return }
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

  func sessionActivationDidChange(_ activated: Bool) {
    if activated {
      flushPendingAcks()
    }
    publishState()
  }

  func sessionStateDidChange() {
    publishState()
  }

  func sessionReachabilityDidChange() {
    publishState()
  }

  func sessionDidDeactivate() {
    session?.activate()
  }

  func receiveFile(at url: URL, metadata: [String: Any]?) {
    guard let metadata, let parsed = WatchFileMetadata(dictionary: metadata) else { return }
    onReceiveFile(url, parsed)
  }

  private func publishState() {
    guard let session else {
      DispatchQueue.main.async { [weak self] in
        self?.onReachabilityChange?(false)
        self?.onCompanionStateChange?(.unavailable)
      }
      return
    }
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
}

#if canImport(WatchConnectivity)
final class PhoneWatchWCSessionAdapter: NSObject, PhoneWatchSession, WCSessionDelegate {
  private let session = WCSession.default
  private weak var connectivity: PhoneWatchConnectivity?

  var isReachable: Bool { session.isReachable }
  var isPaired: Bool { session.isPaired }
  var isWatchAppInstalled: Bool { session.isWatchAppInstalled }
  var isActivated: Bool { session.activationState == .activated }

  func connect(_ connectivity: PhoneWatchConnectivity) {
    self.connectivity = connectivity
    session.delegate = self
  }

  func activate() {
    session.activate()
  }

  func transferUserInfo(_ payload: [String: Any]) {
    session.transferUserInfo(payload)
  }

  func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
    connectivity?.sessionActivationDidChange(activationState == .activated)
  }

  func sessionDidBecomeInactive(_ session: WCSession) {}

  func sessionDidDeactivate(_ session: WCSession) {
    connectivity?.sessionDidDeactivate()
  }

  func sessionWatchStateDidChange(_ session: WCSession) {
    connectivity?.sessionStateDidChange()
  }

  func sessionReachabilityDidChange(_ session: WCSession) {
    connectivity?.sessionReachabilityDidChange()
  }

  func session(_ session: WCSession, didReceive file: WCSessionFile) {
    connectivity?.receiveFile(at: file.fileURL, metadata: file.metadata)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {}

  func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {}
}
#endif
