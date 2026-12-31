import Foundation

/// The next calendar event and the last note of the same meeting. Home finds
/// it once; Ask AI and the notice before the meeting read it.
struct NextMeetingNote: Equatable, Sendable {
  var eventID: String
  var title: String
  var start: Date
  var recordID: UUID
}
