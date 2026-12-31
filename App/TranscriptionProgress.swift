import Foundation

/// How far a transcription has really got. Measured in settled audio, never guessed.
struct TranscriptionProgress: Equatable, Sendable {
  var heard: TimeInterval
  var total: TimeInterval
  /// Lines that are already settled. Speaker names come later.
  var lines: [TranscriptSegment]

  var fraction: Double { total > 0 ? min(max(heard / total, 0), 1) : 0 }

  /// 「48分のうち30分」. Short audio has nothing worth counting.
  var label: String? {
    guard total >= 120 else { return nil }
    let all = Int((total / 60).rounded(.up))
    let done = heard >= total ? all : Int(heard / 60)
    return done > 0 ? "\(all)分のうち\(done)分" : "\(all)分の音声です"
  }
}
