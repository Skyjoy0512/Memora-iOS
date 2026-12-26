import Foundation
import Observation

/// Holds the coming calendar events for the Files screen. Keeping them out of
/// the view lets the screen decide whether to draw the row at all, so nothing
/// empty is left behind when no meeting is coming up.
@Observable
final class UpcomingMeetingStore {
  private(set) var meetings: [UpcomingMeeting] = []
  #if DEBUG
  private var isPreview = false
  #endif

  /// Re-reads the coming events, or clears them when the calendar is not
  /// available. Only assigned on change, so a refresh does not redraw the row.
  #if DEBUG
  /// Internal screenshot hook: a visual event without writing to EventKit.
  func setPreviewMeetings(_ meetings: [UpcomingMeeting]) {
    isPreview = true
    self.meetings = meetings
  }
  #endif

  func refresh() async {
    #if DEBUG
    guard !isPreview else { return }
    #endif
    guard CalendarService.access == .granted else {
      if !meetings.isEmpty { meetings = [] }
      return
    }
    let stored = UserDefaults.standard.string(forKey: "memora.journal.calendarIDs") ?? ""
    let ids = stored.split(separator: "\n").map(String.init)
    let fresh = await CalendarService.upcoming(limit: 10,
      calendarIdentifiers: ids.isEmpty ? nil : ids)
    if fresh != meetings { meetings = fresh }
  }
}
