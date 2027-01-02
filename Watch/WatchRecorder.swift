import AVFAudio
import Foundation

enum WatchRecorderError: Error {
  case cannotStart
  case stoppedUnexpectedly
}

/// Records AAC mono at 64 kbps into one m4a file per part. A new part is
/// started for every 15-minute rotation and every resume after an interruption,
/// never by appending to or overwriting an existing file.
final class WatchRecorder: NSObject, WatchAudioRecording, AVAudioRecorderDelegate {
  private var recorder: AVAudioRecorder?
  private var preparedRecorder: AVAudioRecorder?
  private var preparedStart: WatchRecorderStart?
  /// Reflects the system recorder itself so a silent stop is noticed by the
  /// UI timer even if no delegate callback arrives.
  var isRecording: Bool { recorder?.isRecording == true }
  private(set) var currentURL: URL?
  private var intentionalStop = false
  var onUnexpectedStop: ((Error?) -> Void)?

  var currentTime: TimeInterval {
    recorder?.currentTime ?? 0
  }

  @discardableResult
  func start(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart {
    _ = try prepare(recordingID: recordingID, partIndex: partIndex, directory: directory)
    return try startPrepared()
  }

  /// Creates and prepares the next part without starting it, so a rotation can
  /// switch files with as little gap as possible.
  @discardableResult
  func prepare(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart {
    cancelPrepared()
    try configureSession()
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    var index = max(0, partIndex)
    var url = directory.appendingPathComponent(String(format: "part-%03d.m4a", index))
    while FileManager.default.fileExists(atPath: url.path) {
      index += 1
      url = directory.appendingPathComponent(String(format: "part-%03d.m4a", index))
    }
    let settings: [String: Any] = [
      AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
      AVSampleRateKey: 44_100.0,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: 64_000,
      AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]
    let newRecorder: AVAudioRecorder
    do {
      newRecorder = try AVAudioRecorder(url: url, settings: settings)
    } catch {
      try? FileManager.default.removeItem(at: url)
      throw error
    }
    newRecorder.delegate = self
    newRecorder.isMeteringEnabled = true
    guard newRecorder.prepareToRecord() else {
      try? FileManager.default.removeItem(at: url)
      throw WatchRecorderError.cannotStart
    }
    preparedRecorder = newRecorder
    preparedStart = WatchRecorderStart(index: index, url: url)
    return WatchRecorderStart(index: index, url: url)
  }

  /// Removes a prepared part that never started recording. Started files are
  /// tracked separately in `currentURL` and are never removed here.
  func cancelPrepared() {
    preparedRecorder?.stop()
    if let url = preparedStart?.url {
      try? FileManager.default.removeItem(at: url)
    }
    preparedRecorder = nil
    preparedStart = nil
  }

  @discardableResult
  func startPrepared() throws -> WatchRecorderStart {
    guard let preparedRecorder, let preparedStart else {
      throw WatchRecorderError.cannotStart
    }
    guard preparedRecorder.record() else {
      let url = preparedStart.url
      self.preparedRecorder = nil
      self.preparedStart = nil
      try? FileManager.default.removeItem(at: url)
      throw WatchRecorderError.cannotStart
    }
    intentionalStop = false
    recorder = preparedRecorder
    currentURL = preparedStart.url
    self.preparedRecorder = nil
    self.preparedStart = nil
    return preparedStart
  }

  /// Stops the recorder and returns the part file URL, even if the system had
  /// already stopped the recorder before this call.
  func stop() -> URL? {
    let url = currentURL
    intentionalStop = true
    recorder?.stop()
    recorder = nil
    currentURL = nil
    return url
  }

  func updateMeter() -> Double {
    guard let recorder, recorder.isRecording else { return 0 }
    recorder.updateMeters()
    let decibels = Double(recorder.averagePower(forChannel: 0))
    guard decibels.isFinite else { return 0 }
    return max(0, min(1, (decibels + 50) / 50))
  }

  func deactivateSession() {
    try? AVAudioSession.sharedInstance().setActive(false, options: [])
  }

  private func configureSession() throws {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers])
    try session.setActive(true)
  }

  // MARK: - AVAudioRecorderDelegate

  func audioRecorderDidFinishRecording(_ recorder: AVAudioRecorder, successfully flag: Bool) {
    guard !intentionalStop, recorder === self.recorder else { return }
    let error: Error? = flag ? nil : WatchRecorderError.stoppedUnexpectedly
    DispatchQueue.main.async { [weak self] in
      self?.onUnexpectedStop?(error)
    }
  }

  func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
    guard !intentionalStop, recorder === self.recorder else { return }
    DispatchQueue.main.async { [weak self] in
      self?.onUnexpectedStop?(error ?? WatchRecorderError.stoppedUnexpectedly)
    }
  }
}
