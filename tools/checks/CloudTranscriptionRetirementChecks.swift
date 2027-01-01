import Foundation

/// In-memory stand-in, so the check never touches the Mac's own Keychain.
/// `failing` holds accounts whose deletion is refused, as on a locked phone.
enum KeychainStore {
  nonisolated(unsafe) static var items: [String: String] = [:]
  nonisolated(unsafe) static var failing: Set<String> = []

  @discardableResult
  static func set(_ value: String?, forKey key: String) -> Bool {
    if failing.contains(key) { return false }
    items[key] = value
    return true
  }
}

@main
struct CloudTranscriptionRetirementChecks {
  static let keptKeys = ["ai.openAI": "answers", "ai.deepSeek": "summary", "integration.notion": "notion"]

  static func main() {
    let suite = "CloudTranscriptionRetirementChecks-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }

    // The literal names are what shipped builds stored; do not derive them from
    // the production constants, or a renamed constant would pass unnoticed.
    let engines: [(stored: String?, expected: String?)] = [
      ("cloud", "speechAnalyzer"), ("automatic", "automatic"),
      ("speechAnalyzer", "speechAnalyzer"), ("onDevice", "onDevice"), (nil, nil)
    ]
    for engine in engines {
      seed(defaults, suite: suite, engine: engine.stored)
      CloudTranscriptionRetirement.migrate(defaults: defaults)
      expectRetired(defaults, engine: engine.expected)
      // It runs on every launch, so a second run must change nothing.
      CloudTranscriptionRetirement.migrate(defaults: defaults)
      expectRetired(defaults, engine: engine.expected)
    }

    // A deletion refused at launch is retried by the run after unlocking.
    seed(defaults, suite: suite, engine: "cloud")
    KeychainStore.failing = ["transcription.openAI", "transcription.deepgram"]
    CloudTranscriptionRetirement.migrate(defaults: defaults)
    precondition(KeychainStore.items["transcription.openAI"] != nil, "fixture did not refuse the deletion")
    KeychainStore.failing = []
    CloudTranscriptionRetirement.migrate(defaults: defaults)
    expectRetired(defaults, engine: "speechAnalyzer")

    // A new install gains no settings from the migration.
    defaults.removePersistentDomain(forName: suite)
    KeychainStore.items = [:]
    CloudTranscriptionRetirement.migrate(defaults: defaults)
    precondition((defaults.persistentDomain(forName: suite) ?? [:]).isEmpty, "new install was written to")

    print("CloudTranscriptionRetirementChecks: passed (cloud to on-device, other engines kept, retired keys and Deepgram consent removed, AI keys and OpenAI consent kept, repeat runs, retry after refused deletion; Keychain is a fixture)")
  }

  static func seed(_ defaults: UserDefaults, suite: String, engine: String?) {
    defaults.removePersistentDomain(forName: suite)
    if let engine { defaults.set(engine, forKey: "memora.transcriptionEngine") }
    defaults.set("deepgram", forKey: "memora.transcriptionProvider")
    defaults.set(true, forKey: "memora.transcription.openAI.triesNewModel")
    defaults.set("english", forKey: "memora.transcriptionLanguage")
    defaults.set(["openAI": 1.0, "deepgram": 2.0], forKey: "memora.cloudAIConsent.v1")
    KeychainStore.failing = []
    KeychainStore.items = keptKeys.merging(
      ["transcription.openAI": "audio", "transcription.deepgram": "audio"]) { kept, _ in kept }
  }

  static func expectRetired(_ defaults: UserDefaults, engine: String?) {
    precondition(defaults.string(forKey: "memora.transcriptionEngine") == engine, "engine is not \(engine ?? "unset")")
    precondition(defaults.object(forKey: "memora.transcriptionProvider") == nil, "provider kept")
    precondition(defaults.object(forKey: "memora.transcription.openAI.triesNewModel") == nil, "model switch kept")
    precondition(defaults.string(forKey: "memora.transcriptionLanguage") == "english", "language changed")
    precondition(defaults.dictionary(forKey: "memora.cloudAIConsent.v1") as? [String: Double] == ["openAI": 1.0],
                 "consent is not OpenAI only")
    precondition(KeychainStore.items == keptKeys, "wrong keys remain")
  }
}
