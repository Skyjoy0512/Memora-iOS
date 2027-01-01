import Foundation

/// Cloud transcription is gone. People who chose the cloud move to the
/// on-device engine, and the retired provider keys are removed at launch.
enum CloudTranscriptionRetirement {
  static let engineKey = "memora.transcriptionEngine"
  static let providerKey = "memora.transcriptionProvider"
  static let legacyModelKey = "memora.transcription.openAI.triesNewModel"
  static let retiredKeyAccounts = ["transcription.openAI", "transcription.deepgram"]

  static func migrate(defaults: UserDefaults = .standard) {
    if defaults.string(forKey: engineKey) == "cloud" {
      defaults.set("speechAnalyzer", forKey: engineKey)
    }
    defaults.removeObject(forKey: providerKey)
    defaults.removeObject(forKey: legacyModelKey)
    for account in retiredKeyAccounts {
      _ = KeychainStore.set(nil, forKey: account)
    }
    if var records = defaults.dictionary(forKey: CloudAIConsentStore.storageKey) as? [String: Double],
       records.removeValue(forKey: "deepgram") != nil {
      defaults.set(records, forKey: CloudAIConsentStore.storageKey)
    }
  }
}
