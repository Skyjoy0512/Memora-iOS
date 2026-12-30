import Foundation

/// What one voice in a record sounded like, kept until it has a name. It holds
/// no voice features, only which remembered voice to ask about.
struct SpeakerNameHint: Codable, Equatable, Sendable {
  static let storageKey = "memora.speakerNameHints.v1"
  static let maximumEntries = 256

  var recordID: UUID
  var speakerID: String
  var profileID: UUID
}
