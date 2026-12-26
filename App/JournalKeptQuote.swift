import Foundation

/// One word the person chose to keep from a day's recap: the record it came
/// from, its time in the recording (when it is a spoken line), and the words
/// themselves. Preferences store it on this device only.
struct JournalKeptQuote: Codable, Equatable {
  var meetingID: UUID?
  var timestamp: TimeInterval?
  var text: String
}
