import AVFoundation
import Foundation

enum WatchAudioFile {
  static func duration(at url: URL) -> TimeInterval? {
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    guard let file = try? AVAudioFile(forReading: url) else { return nil }
    let sampleRate = file.fileFormat.sampleRate
    guard sampleRate > 0 else { return nil }
    let seconds = Double(file.length) / sampleRate
    return seconds > 0 ? seconds : nil
  }

  static func isPlayable(at url: URL) -> Bool {
    duration(at: url) != nil
  }

  static func creationDate(of url: URL) -> Date {
    if let values = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey]) {
      if let created = values.creationDate { return created }
      if let modified = values.contentModificationDate { return modified }
    }
    return Date()
  }

  static func isAudioFile(_ url: URL) -> Bool {
    ["m4a", "caf", "wav", "aiff", "aif"].contains(url.pathExtension.lowercased())
  }
}
