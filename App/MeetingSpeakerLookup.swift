import Foundation

/// Links a transcript speaker label to a registered person when the stored
/// speaker ID names that person, or when the name identifies exactly one
/// person. Anything ambiguous stays an anonymous face.
enum MeetingSpeakerLookup {
  static func person(for speaker: String, speakerID: String?, in people: [Person]) -> Person? {
    let trimmedID = speakerID?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    if !trimmedID.isEmpty, let id = UUID(uuidString: trimmedID),
       let match = people.first(where: { $0.id == id }) {
      return match
    }
    return PersonIdentity.uniqueMatch(for: speaker, in: people)
  }
}
