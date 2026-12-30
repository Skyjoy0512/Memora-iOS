import AVFAudio
import Foundation

/// How loud the recording is along its length, read from the audio itself: a
/// few short windows per bar, so a two-hour record opens as fast as a memo.
enum PlaybackWaveform {
  static let barCount = 84

  static func levels(of input: AudioPlaybackInput) async -> [Float] {
    await Task.detached(priority: .userInitiated) { (try? read(input)) ?? [] }.value
  }

  private nonisolated static func read(_ input: AudioPlaybackInput) throws -> [Float] {
    let scope = input.scopeURL
    let accessed = scope.startAccessingSecurityScopedResource()
    defer { if accessed { scope.stopAccessingSecurityScopedResource() } }
    let urls: [URL] = switch input {
    case .file(let url): [url]
    case .parts(let manifest, let directory): manifest.parts.map { directory.appendingPathComponent($0.fileName) }
    }
    let files = try urls.map { try AVAudioFile(forReading: $0) }
    let total = files.reduce(Int64(0)) { $0 + $1.length }
    guard total > 0 else { return [] }
    var levels = [Float](repeating: 0, count: barCount)
    for bar in 0..<barCount {
      for step in 0..<3 {
        try Task.checkCancellation()
        var frame = Int64((Double(bar) + (Double(step) + 0.5) / 3) / Double(barCount) * Double(total))
        guard let file = files.first(where: { file in
          if frame < file.length { return true }
          frame -= file.length
          return false
        }) else { continue }
        levels[bar] = max(levels[bar], try loudness(of: file, at: frame))
      }
    }
    guard let peak = levels.max(), peak > 0 else { return levels }
    return levels.map { ($0 / peak).squareRoot() }
  }

  private nonisolated static func loudness(of file: AVAudioFile, at frame: Int64) throws -> Float {
    guard let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 2_048) else { return 0 }
    file.framePosition = min(max(0, frame), max(0, file.length - 2_048))
    try file.read(into: buffer, frameCount: 2_048)
    guard let samples = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return 0 }
    var energy: Float = 0
    for index in 0..<Int(buffer.frameLength) { energy += samples[index] * samples[index] }
    let value = (energy / Float(buffer.frameLength)).squareRoot()
    return value.isFinite ? value : 0
  }
}
