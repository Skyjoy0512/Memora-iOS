import AVFAudio
import Foundation

/// Watches the host sample clock across input-tap callbacks so a dropped or
/// repeated buffer is noticed instead of being compressed into the recording
/// timeline. Some devices deliver buffers without a valid sample time; those
/// cannot be checked and are treated as continuous.
///
/// None of these verdicts ends a recording. Real microphones, and Bluetooth
/// ones above all, skip now and then; a meeting must not stop because of it.
struct RecordingInputContinuity {
  enum Verdict: Equatable {
    case first
    case continuous
    case empty
    /// Frames of the source clock that never arrived.
    case gap(missing: Int64)
    /// The same moment delivered twice; the second copy is dropped.
    case duplicate
    /// The clock went back further than a repeat explains, so it started over.
    case restarted
    case unchecked
  }

  /// Rounding in the system's own rate conversion, not a loss.
  static let tolerance: Int64 = 32

  /// Some inputs count time at another rate than the buffers they deliver, so
  /// every buffer looks like a skip. After this many in a row the clock is not
  /// believed any more: filling each "gap" would shred the recording.
  static let distrustAfter = 3

  private var nextSampleTime: AVAudioFramePosition?
  private var mismatches = 0

  mutating func observe(sampleTime: AVAudioFramePosition?, frames: AVAudioFrameCount) -> Verdict {
    guard frames > 0 else { return .empty }
    guard let sampleTime, mismatches < Self.distrustAfter else {
      nextSampleTime = nil
      return .unchecked
    }
    let length = AVAudioFramePosition(frames)
    guard let expected = nextSampleTime else {
      nextSampleTime = sampleTime + length
      return .first
    }
    let difference = sampleTime - expected
    if difference < -Self.tolerance, sampleTime + length <= expected + Self.tolerance,
       -difference <= length * 2 {
      return .duplicate
    }
    nextSampleTime = sampleTime + length
    if abs(difference) <= Self.tolerance {
      mismatches = 0
      return .continuous
    }
    mismatches += 1
    if mismatches >= Self.distrustAfter { return .unchecked }
    return difference > 0 ? .gap(missing: difference) : .restarted
  }

  mutating func reset() {
    nextSampleTime = nil
    mismatches = 0
  }
}
