import Foundation
import SwiftUI

struct UpcomingMeeting: Identifiable, Hashable {
  var id: String
  var title: String
  var start: Date
  var end: Date
  /// The invitation carries a Zoom, Meet, Teams or Webex link, so the web
  /// meeting recording is offered first.
  var isOnline = false
  /// The colour of the calendar the event is in, as the Calendar app shows it.
  var calendarColor: Color?
  /// Attendee names the calendar already knows, when the account exposes them.
  var attendees: [String] = []
}
