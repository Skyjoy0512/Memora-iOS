#if DEBUG
import Foundation

/// DEBUG-only bridge that delivers audio files and metadata placed in
/// Documents/WatchImportTest as if they arrived from the Watch, through the
/// same receive function the WatchConnectivity delegate uses.
@MainActor
enum WatchImportDebugFixture {
  static var folderURL: URL {
    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    return documents.appendingPathComponent("WatchImportTest", isDirectory: true)
  }

  static func processPending(on model: MemoraModel) {
    let manager = FileManager.default
    try? manager.createDirectory(at: folderURL, withIntermediateDirectories: true)
    guard let files = try? manager.contentsOfDirectory(at: folderURL, includingPropertiesForKeys: nil) else { return }
    let metadataFiles = files.filter { $0.pathExtension == "json" }
      .sorted { $0.lastPathComponent < $1.lastPathComponent }
    for metadataFile in metadataFiles {
      guard let data = try? Data(contentsOf: metadataFile),
            let metadata = try? JSONDecoder().decode(WatchFileMetadata.self, from: data)
      else { continue }
      let audio = folderURL.appendingPathComponent(String(format: "part-%03d.m4a", metadata.partIndex))
      guard manager.fileExists(atPath: audio.path) else { continue }
      print("WATCH_DEBUG test-receive id=\(metadata.recordingID.uuidString) part=\(metadata.partIndex)/\(metadata.partCount) final=\(metadata.isFinal) start=\(metadata.recordingStartedAt.timeIntervalSince1970) duration=\(metadata.duration)")
      model.receiveWatchAudioForTesting(fileURL: audio, metadata: metadata)
      if !manager.fileExists(atPath: audio.path) {
        try? manager.removeItem(at: metadataFile)
      }
    }
  }

  static let folderArgument = "-watch-import-test-folder"

  static func startWatcherIfRequested(on model: MemoraModel) -> Timer? {
    guard ProcessInfo.processInfo.arguments.contains(folderArgument) else { return nil }
    try? FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
    let timer = Timer(timeInterval: 0.5, repeats: true) { _ in
      Task { @MainActor in
        WatchImportDebugFixture.processPending(on: model)
      }
    }
    RunLoop.main.add(timer, forMode: .common)
    return timer
  }
}
#endif
