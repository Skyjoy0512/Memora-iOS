import Foundation

struct WatchRecorderStart: Equatable, Sendable {
  let index: Int
  let url: URL
}

/// The recording dependency used by the Watch recording engine. The real
/// implementation is `WatchRecorder`; tests substitute a fake recorder.
protocol WatchAudioRecording: AnyObject {
  var isRecording: Bool { get }
  var currentTime: TimeInterval { get }
  var currentURL: URL? { get }
  var onUnexpectedStop: ((Error?) -> Void)? { get set }

  func start(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart
  func prepare(recordingID: UUID, partIndex: Int, directory: URL) throws -> WatchRecorderStart
  func startPrepared() throws -> WatchRecorderStart
  func cancelPrepared()
  func stop() -> URL?
  func updateMeter() -> Double
  func deactivateSession()
}
