import Foundation

/// One rename just saved from the speaker sheet. Delays are keyed by the
/// segment IDs that were on screen, in visible order.
struct SpeakerRenamePulse: Equatable {
  var id = UUID()
  var oldName: String
  var newName: String
  var speakerID: String?
  var delays: [UUID: Double]
}
