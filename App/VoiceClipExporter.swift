@preconcurrency import AVFoundation
import Foundation

/// Joins one person's lines of a recording into a short file to learn a voice
/// from. The recording itself is only read.
enum VoiceClipExporter {
  static func export(_ spans: [SpeakerInterval], from input: AudioPlaybackInput) async throws -> URL {
    let scope = input.scopeURL
    let accessed = scope.startAccessingSecurityScopedResource()
    defer { if accessed { scope.stopAccessingSecurityScopedResource() } }
    let parts: [(url: URL, offset: TimeInterval)] = switch input {
    case .file(let url): [(url, 0)]
    case .parts(let manifest, let directory):
      manifest.parts.map { (directory.appendingPathComponent($0.fileName), Double($0.frameOffset) / Double(manifest.sampleRate)) }
    }
    let composition = AVMutableComposition()
    guard let track = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid) else {
      throw SpeakerProcessingFailure.storageFailure
    }
    var cursor = CMTime.zero
    for part in parts {
      let asset = AVURLAsset(url: part.url)
      guard let source = try await asset.loadTracks(withMediaType: .audio).first else { continue }
      let length = try await asset.load(.duration).seconds
      for span in spans {
        try Task.checkCancellation()
        let start = max(0, span.start - part.offset)
        let end = min(length, span.end - part.offset)
        guard end - start >= 0.5 else { continue }
        let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 44_100),
                                end: CMTime(seconds: end, preferredTimescale: 44_100))
        try track.insertTimeRange(range, of: source, at: cursor)
        cursor = cursor + range.duration
      }
    }
    guard cursor.seconds >= VoiceEnrollmentService.minimumDuration,
          let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetAppleM4A) else {
      throw SpeakerProcessingFailure.noSpeech
    }
    let output = try VoiceProfileFiles.prepareDirectory().appendingPathComponent("Memora-\(UUID().uuidString).m4a")
    do {
      try await session.export(to: output, as: .m4a)
    } catch {
      try? FileManager.default.removeItem(at: output)
      throw error
    }
    try? FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: output.path)
    return output
  }
}
