import Foundation
import Observation

struct BridgeShareSettings: Codable, Hashable, Sendable {
  var isEnabled = false
  var includeTranscripts = true
  var includeSummaries = true
  var includeNotes = false
  var includeKnowledge = false
  var includeTasks = false
  var includeDocuments = false
  var includePeople = false
  var folderIDs: [UUID] = []
  /// A policy revision orders share-policy changes so an older sync cannot
  /// re-enable sharing after the person stopped it.
  var policyRevision = 1
  /// A stop request that has not reached the Bridge yet.
  var pendingRemoval = false

  init() {}

  private enum CodingKeys: String, CodingKey {
    case isEnabled, includeTranscripts, includeSummaries, includeNotes, includeKnowledge
    case includeTasks, includeDocuments, includePeople, folderIDs, policyRevision, pendingRemoval
  }

  init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    isEnabled = try values.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? false
    includeTranscripts = try values.decodeIfPresent(Bool.self, forKey: .includeTranscripts) ?? true
    includeSummaries = try values.decodeIfPresent(Bool.self, forKey: .includeSummaries) ?? true
    includeNotes = try values.decodeIfPresent(Bool.self, forKey: .includeNotes) ?? false
    includeKnowledge = try values.decodeIfPresent(Bool.self, forKey: .includeKnowledge) ?? false
    includeTasks = try values.decodeIfPresent(Bool.self, forKey: .includeTasks) ?? false
    includeDocuments = try values.decodeIfPresent(Bool.self, forKey: .includeDocuments) ?? false
    includePeople = try values.decodeIfPresent(Bool.self, forKey: .includePeople) ?? false
    folderIDs = try values.decodeIfPresent([UUID].self, forKey: .folderIDs) ?? []
    policyRevision = try values.decodeIfPresent(Int.self, forKey: .policyRevision) ?? 1
    pendingRemoval = try values.decodeIfPresent(Bool.self, forKey: .pendingRemoval) ?? false
  }

  mutating func bumpPolicy() {
    policyRevision = max(1, policyRevision &+ 1)
  }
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
