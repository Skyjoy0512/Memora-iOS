import Foundation

/// The microphone level is read only while the recording UI is on screen. The
/// compact card draws a live waveform, so it must keep the meter active just as
/// the expanded overview does; only the notes/transcript editor opts out.
enum RecordingMeterPolicy {
  static func isActive(isShowingDetails: Bool, sceneActive: Bool) -> Bool {
    !isShowingDetails && sceneActive
  }
}
