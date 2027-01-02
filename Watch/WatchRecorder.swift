import AVFAudio
import Foundation

enum WatchRecorderError: Error {
  case cannotStart
}

/// Records AAC mono at 64 kbps into one m4a file per part. A new part is
/// started for every 15-minute rotation and every resume after an interruption,
/// never by appending to an existing file.
final class WatchRecorder {
  private var recorder: AVAudioRecorder?
  private(set) var isRecording = false
  private(set) var currentURL: URL?

  var currentTime: TimeInterval {
    recorder?.currentTime ?? 0
  }

  @discardableResult
  func start(recordingID: UUID, partIndex: Int, directory: URL) throws -> URL {
    try configureSession()
    let url = directory.appendingPathComponent(String(format: "part-%03d.m4a", partIndex))
    if FileManager.default.fileExists(atPath: url.path) {
      try? FileManager.default.removeItem(at: url)
    }
    let settings: [String: Any] = [
      AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
      AVSampleRateKey: 44_100.0,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: 64_000,
      AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue,
    ]
    let newRecorder = try AVAudioRecorder(url: url, settings: settings)
    newRecorder.isMeteringEnabled = true
    guard newRecorder.prepareToRecord(), newRecorder.record() else {
      throw WatchRecorderError.cannotStart
    }
    recorder = newRecorder
    currentURL = url
    isRecording = true
    return url
  }

  @discardableResult
  func stop() -> TimeInterval {
    guard let recorder else { return 0 }
    let duration = recorder.currentTime
    recorder.stop()
    self.recorder = nil
    isRecording = false
    return duration
  }

  /// Returns the normalized input level (0...1) for the voice ring.
  func updateMeter() -> Double {
    guard let recorder, recorder.isRecording else { return 0 }
    recorder.updateMeters()
    let decibels = Double(recorder.averagePower(forChannel: 0))
    guard decibels.isFinite else { return 0 }
    return max(0, min(1, (decibels + 50) / 50))
  }

  private func configureSession() throws {
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playAndRecord, mode: .default, options: [.mixWithOthers])
    try session.setActive(true)
  }
}
