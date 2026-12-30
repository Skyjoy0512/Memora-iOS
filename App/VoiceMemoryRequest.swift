import Foundation

/// One voice worth remembering after it got a name.
struct VoiceMemoryRequest: Identifiable, Hashable {
  var meetingID: UUID
  var speakerID: String
  /// Nil for the person's own voice.
  var personID: UUID?
  var id: String { meetingID.uuidString + speakerID }

  /// The person's own voice first; someone else only from their second record
  /// on, and each only asked about once.
  @MainActor
  static func next(after choices: [String: SpeakerNameChoice], meetingID: UUID, model: MemoraModel) -> VoiceMemoryRequest? {
    guard let transcript = model.meeting(id: meetingID)?.transcript else { return nil }
    func canLearn(_ speakerID: String) -> Bool { SpeakerVoice.clipSpans(of: speakerID, in: transcript) != nil }
    if model.speakerProfile == nil, !SpeakerNamingPreferences.wasAsked(nil),
       let own = choices.first(where: { $0.value == .me && canLearn($0.key) }) {
      return VoiceMemoryRequest(meetingID: meetingID, speakerID: own.key, personID: nil)
    }
    for (speakerID, choice) in choices.sorted(by: { $0.key < $1.key }) {
      guard case .person(let id) = choice, model.knownVoice(of: id) == nil, !SpeakerNamingPreferences.wasAsked(id),
            model.meetingCount(forPerson: id) >= 2, canLearn(speakerID) else { continue }
      return VoiceMemoryRequest(meetingID: meetingID, speakerID: speakerID, personID: id)
    }
    return nil
  }
}
