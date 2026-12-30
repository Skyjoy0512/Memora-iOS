import Foundation

/// The voices of other people, each kept only after they agreed. Same place and
/// same protection as the person's own: encrypted, on this iPhone, outside
/// every backup and share.
enum KnownVoiceStore {
  private static let storage = SpeakerProfileStorage(
    directory: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("KnownVoices", isDirectory: true),
    defaults: .standard, keychainService: "app.memora.known-voices", revokedKey: "memora.knownVoicesRevoked")

  static func loadAll() -> [SpeakerProfile] {
    storage.storedIDs.compactMap { try? storage.load($0) }.filter { !$0.isCurrentUser }
  }

  static func save(_ profile: SpeakerProfile) throws {
    try storage.save(profile)
    storage.activate()
  }

  static func remove(_ id: UUID) throws { try storage.remove(id) }
  static func deleteAll() throws { try storage.delete() }
}
