import Foundation

/// The answer for one voice in a record.
enum SpeakerNameChoice: Hashable, Sendable {
  case me
  case person(UUID)
  case newPerson(String)
}
