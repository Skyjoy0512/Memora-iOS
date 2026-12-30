import Foundation
import Observation

/// Holds the coming calendar events for the Files screen. Keeping them out of
/// the view lets the screen decide whether to draw the row at all, so nothing
/// empty is left behind when no meeting is coming up.
@Observable
final class UpcomingMeetingStore {
  private(set) var meetings: [UpcomingMeeting] = []
  private(set) var todayMeetings: [UpcomingMeeting] = []
  private(set) var previewNow: Date? = nil
  #if DEBUG
  private var isPreview = false
  #endif

  /// Re-reads the coming events, or clears them when the calendar is not
  /// available. Only assigned on change, so a refresh does not redraw the row.
  #if DEBUG
  /// Internal screenshot hook: a visual event without writing to EventKit.
  func setPreviewMeetings(_ meetings: [UpcomingMeeting], now: Date? = nil) {
    isPreview = true
    self.meetings = meetings
    self.previewNow = now
    let calendar = Calendar.current
    let day = now ?? .now
    self.todayMeetings = meetings.filter { calendar.isDate($0.start, inSameDayAs: day) }
  }
  #endif

  func refresh() async {
    #if DEBUG
    guard !isPreview else { return }
    #endif
    guard CalendarService.access == .granted else {
      if !meetings.isEmpty { meetings = [] }
      if !todayMeetings.isEmpty { todayMeetings = [] }
      return
    }
    let stored = UserDefaults.standard.string(forKey: "memora.journal.calendarIDs") ?? ""
    let ids = stored.split(separator: "\n").map(String.init)
    let filter = ids.isEmpty ? nil : ids
    let fresh = await CalendarService.upcoming(limit: 10, calendarIdentifiers: filter)
    let today = await CalendarService.todayEvents(calendarIdentifiers: filter)
    if fresh != meetings { meetings = fresh }
    if today != todayMeetings { todayMeetings = today }
  }
}
