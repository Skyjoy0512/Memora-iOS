import AVFoundation
import Foundation

enum AudioConcatenatorError: Error {
  case noParts
  case unreadablePart
  case noAudioTrack
  case cannotCreateExportSession
}

/// Joins the 15-minute AAC parts in order into one m4a file for the note.
/// Any unreadable or empty part fails the whole join so the Watch keeps its
/// original audio and no "saved" acknowledgement is sent.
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
      let duration: CMTime
      let tracks: [AVAssetTrack]
      do {
        duration = try await asset.load(.duration)
        tracks = try await asset.loadTracks(withMediaType: .audio)
      } catch {
        throw AudioConcatenatorError.unreadablePart
      }
      guard let audioTrack = tracks.first, duration.isValid, duration > .zero else {
        throw AudioConcatenatorError.unreadablePart
      }
      do {
        try track.insertTimeRange(
          CMTimeRange(start: .zero, duration: duration),
          of: audioTrack,
          at: cursor
        )
      } catch {
        throw AudioConcatenatorError.unreadablePart
      }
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
    do {
      try await exporter.export(to: outputURL, as: .m4a)
    } catch {
      try? FileManager.default.removeItem(at: outputURL)
      throw error
    }
  }

  static func duration(of url: URL) async -> TimeInterval? {
    let asset = AVURLAsset(url: url)
    guard let duration = try? await asset.load(.duration),
          duration.isValid,
          duration > .zero
    else { return nil }
    return duration.seconds
  }
}
