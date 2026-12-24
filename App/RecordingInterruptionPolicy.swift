import Foundation

/// Distinguishes a manual pause from one caused by an audio interruption.
/// Only an interruption pause may auto-resume or emit a still-paused alert.
enum RecordingInterruptionPolicy {
  static func shouldMarkPausedByInterruption(wasPaused: Bool) -> Bool {
    !wasPaused
  }

  static func shouldAutoResume(pausedByInterruption: Bool, shouldResume: Bool,
                               isForeground: Bool, isRecording: Bool, isRecordingPaused: Bool) -> Bool {
    pausedByInterruption && shouldResume && isForeground && isRecording && isRecordingPaused
  }

  static func shouldNotifyStillPaused(pausedByInterruption: Bool, isRecordingPaused: Bool) -> Bool {
    pausedByInterruption && isRecordingPaused
  }
}
