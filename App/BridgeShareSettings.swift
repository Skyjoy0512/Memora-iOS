import Foundation
import Observation

struct BridgeShareSettings: Codable, Hashable, Sendable {
  var isEnabled = false
  var includeTranscripts = true
  var includeSummaries = true
  var includeKnowledge = false
  var includeTasks = false
  var includeDocuments = false
  var includePeople = false
  var folderIDs: [UUID] = []
}

@MainActor
@Observable
final class BridgeShareSettingsStore {
  static let shared = BridgeShareSettingsStore()
  private static let key = "memora.bridge.share.v1"
  var settings: BridgeShareSettings {
    didSet { persist() }
  }

  init() {
    if let data = UserDefaults.standard.data(forKey: Self.key),
       let saved = try? JSONDecoder().decode(BridgeShareSettings.self, from: data) {
      settings = saved
    } else {
      settings = BridgeShareSettings()
    }
  }

  private func persist() {
    if let data = try? JSONEncoder().encode(settings) {
      UserDefaults.standard.set(data, forKey: Self.key)
    }
  }
}
