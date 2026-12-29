import AVFAudio
import Foundation

@main
enum RecordingMicrophoneInputChecks {
  static func main() throws {
    // The target timeline is fixed and matches what RecordingChunkWriter accepts.
    let target = RecordingMicrophoneInput.targetFormat
    precondition(target.sampleRate == 44_100 && target.channelCount == 1)
    precondition(target.commonFormat == .pcmFormatFloat32 && !target.isInterleaved)

    // Continuity: a dropped or repeated host buffer is noticed, never merged,
    // and never ends the recording.
    var continuity = RecordingInputContinuity()
    precondition(continuity.observe(sampleTime: nil, frames: 100) == .unchecked)
    precondition(continuity.observe(sampleTime: 0, frames: 100) == .first)
    continuity.reset()
    precondition(continuity.observe(sampleTime: 0, frames: 100) == .first)
    precondition(continuity.observe(sampleTime: 100, frames: 100) == .continuous)
    precondition(continuity.observe(sampleTime: 250, frames: 100) == .gap(missing: 50))
    precondition(continuity.observe(sampleTime: 250, frames: 100) == .duplicate)
    precondition(continuity.observe(sampleTime: 350, frames: 100) == .continuous)
    precondition(continuity.observe(sampleTime: 350, frames: 0) == .empty)
    precondition(continuity.observe(sampleTime: 450, frames: 100) == .continuous)
    continuity.reset()
    precondition(continuity.observe(sampleTime: 900, frames: 10) == .first)

    // A missing clock cannot be checked, and resumes as unverified rather than
    // pretending the previous timeline continued.
    var unchecked = RecordingInputContinuity()
    precondition(unchecked.observe(sampleTime: 0, frames: 10) == .first)
    precondition(unchecked.observe(sampleTime: nil, frames: 10) == .unchecked)
    precondition(unchecked.observe(sampleTime: 20, frames: 10) == .first)

    // Rounding is not a loss, a repeat keeps its place, and a clock that starts
    // over is followed instead of throwing the rest of the meeting away.
    var clock = RecordingInputContinuity()
    precondition(clock.observe(sampleTime: 0, frames: 4_096) == .first)
    precondition(clock.observe(sampleTime: 4_098, frames: 4_096) == .continuous)
    precondition(clock.observe(sampleTime: 4_098, frames: 4_096) == .duplicate)
    precondition(clock.observe(sampleTime: 8_194, frames: 4_096) == .continuous)
    precondition(clock.observe(sampleTime: 0, frames: 4_096) == .restarted)
    precondition(clock.observe(sampleTime: 4_096, frames: 4_096) == .continuous)

    // An input whose clock runs at another rate is believed only briefly.
    var foreign = RecordingInputContinuity()
    let verdicts = (0..<20).map { foreign.observe(sampleTime: Int64($0) * 4_800, frames: 1_600) }
    precondition(verdicts[0] == .first && verdicts[3...].allSatisfy { $0 == .unchecked })

    // A skip becomes the same length of silence; a stopped input does not.
    let fill = { (missing: Int64) in
      RecordingGapFill.chunks(missing: missing, sourceRate: 48_000, targetRate: 44_100, chunk: 4_096)
    }
    precondition(fill(48_000).reduce(0, +) == 44_100 && fill(48_000).allSatisfy { $0 > 0 && $0 <= 4_096 })
    precondition(fill(0).isEmpty && fill(-1).isEmpty && fill(48_000 * 4).isEmpty)
    // Three seconds is 33 buffers, well inside what the writer can hold.
    precondition(fill(48_000 * 3).count == 33)

    // Real hardware may not be 44.1 kHz: the converter produces the target
    // format and owned storage, and a passthrough keeps sample identity.
    let source = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 1)!
    guard let converter = LiveAudioBufferConverter(source: source, target: target) else {
      preconditionFailure("48 kHz mono must convert to the writer format")
    }
    let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: 4_800)!
    input.frameLength = 4_800
    for frame in 0..<Int(input.frameLength) {
      input.floatChannelData![0][frame] = sin(Float(frame) * 0.05) * 0.1
    }
    // Streaming conversion buffers a few input frames, so the ratio is checked
    // over a run of buffers rather than on the first one.
    var totalInput = 0
    var totalOutput = 0
    for _ in 0..<50 {
      guard let converted = try converter.convert(input) else {
        preconditionFailure("conversion produced no audio")
      }
      precondition(converted.format == target && converted.frameLength > 0)
      for frame in 0..<Int(converted.frameLength) {
        precondition(converted.floatChannelData![0][frame].isFinite)
      }
      totalInput += Int(input.frameLength)
      totalOutput += Int(converted.frameLength)
    }
    let ratio = Double(totalOutput) / Double(totalInput)
    precondition(abs(ratio - 44_100.0 / 48_000.0) < 0.01,
      "streamed resampling did not track the sample-rate ratio")

    // Stereo hardware is downmixed, not rejected.
    let stereo = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!
    guard let downmix = LiveAudioBufferConverter(source: stereo, target: target) else {
      preconditionFailure("stereo input must be accepted")
    }
    let stereoSamples = AVAudioPCMBuffer(pcmFormat: stereo, frameCapacity: 960)!
    stereoSamples.frameLength = 960
    for channel in 0..<2 {
      for frame in 0..<960 { stereoSamples.floatChannelData![channel][frame] = 0.25 }
    }
    let mono = try downmix.convert(stereoSamples)!
    precondition(mono.format == target && mono.frameLength > 0)
    precondition(abs(mono.floatChannelData![0][10] - 0.25) < 0.01)

    // Tap timing keeps only durations, bounded, with ordered percentiles.
    var timing = AudioTapTiming()
    for value in 1...100 { timing.record(microseconds: Double(value)) }
    guard let summary = timing.summary else { preconditionFailure("timing summary missing") }
    precondition(summary.samples == 100 && summary.maximumMicroseconds == 100)
    precondition(summary.p50Microseconds <= summary.p95Microseconds &&
      summary.p95Microseconds <= summary.p99Microseconds &&
      summary.p99Microseconds <= summary.maximumMicroseconds)
    for _ in 0..<10_000 { timing.record(microseconds: 1) }
    precondition(timing.summary?.samples == 10_100)

    // Passthrough conversion copies: changing the input later cannot mutate the
    // buffer already handed to the recording sink.
    guard let passthrough = LiveAudioBufferConverter(source: source, target: source) else {
      preconditionFailure("passthrough conversion unavailable")
    }
    let first = try passthrough.convert(input)!
    let saved = first.floatChannelData![0][10]
    input.floatChannelData![0][10] = 0.9
    precondition(first.floatChannelData![0][10] == saved)
    precondition(first !== input)

    print("RecordingMicrophoneInputChecks: passed (44.1 kHz mono target, gap/duplicate/empty clock verdicts, 48 kHz and stereo conversion, owned passthrough copy; AVAudioEngine tap start/stop needs a device)")
  }
}
