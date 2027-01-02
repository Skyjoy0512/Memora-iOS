import AVFoundation
import Foundation

enum AudioConcatenatorError: Error {
  case noParts
  case noAudioTrack
  case cannotCreateExportSession
}

/// Joins the 15-minute AAC parts in order into one m4a file for the note.
enum AudioConcatenator {
  static func concatenate(partURLs: [URL], to outputURL: URL) async throws {
    guard !partURLs.isEmpty else { throw AudioConcatenatorError.noParts }
    let composition = AVMutableComposition()
    guard let track = composition.addMutableTrack(
      withMediaType: .audio,
      preferredTrackID: kCMPersistentTrackID_Invalid
    ) else {
      throw AudioConcatenatorError.noAudioTrack
    }
    var cursor = CMTime.zero
    for url in partURLs {
      let asset = AVURLAsset(url: url)
      let duration = try await asset.load(.duration)
      let tracks = try await asset.loadTracks(withMediaType: .audio)
      guard let audioTrack = tracks.first, duration > .zero else { continue }
      try track.insertTimeRange(
        CMTimeRange(start: .zero, duration: duration),
        of: audioTrack,
        at: cursor
      )
      cursor = CMTimeAdd(cursor, duration)
    }
    guard cursor > .zero else { throw AudioConcatenatorError.noAudioTrack }
    if FileManager.default.fileExists(atPath: outputURL.path) {
      try FileManager.default.removeItem(at: outputURL)
    }
    guard let exporter = AVAssetExportSession(
      asset: composition,
      presetName: AVAssetExportPresetAppleM4A
    ) else {
      throw AudioConcatenatorError.cannotCreateExportSession
    }
    try await exporter.export(to: outputURL, as: .m4a)
  }
}
