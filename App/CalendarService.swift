import EventKit
import Foundation
import SwiftUI

/// Reads the next events from the calendar so Home can offer to record them.
enum CalendarService {
  @MainActor private static var aiObservationStore: EKEventStore?

  /// Keep a store alive so EventKit posts permission/database changes during an AI conversation.
  @MainActor static func beginAIObservation() {
    guard access == .granted, aiObservationStore == nil else { return }
    aiObservationStore = EKEventStore()
  }

  static var access: CalendarAccess {
    switch EKEventStore.authorizationStatus(for: .event) {
    case .fullAccess, .authorized:
      return .granted
    case .denied, .restricted, .writeOnly:
      return .denied
    default:
      return .unknown
    }
  }

  static func requestAccess() async -> Bool {
    do {
      return try await EKEventStore().requestFullAccessToEvents()
    } catch {
      return false
    }
  }

  static func allowsEditing(_ event: EKEvent) -> Bool {
    CalendarEventEditPolicy.allowsEditing(hasFullAccess: access == .granted,
      calendarAllowsChanges: event.calendar?.allowsContentModifications == true,
      isCancelled: event.status == .canceled, isOwnedByCurrentUser: event.organizer?.isCurrentUser ?? true)
  }

  enum AddEventError: Error {
    case accessDenied
    case noCalendar
  }

  /// Adds an event to the default calendar, asking for access first when it
  /// has not been decided yet.
  static func addEvent(title: String, start: Date, end: Date, location: String?, notes: String?) async throws {
    if access != .granted {
      guard await requestAccess() else { throw AddEventError.accessDenied }
    }
    let store = EKEventStore()
    guard let calendar = store.defaultCalendarForNewEvents else { throw AddEventError.noCalendar }
    let event = EKEvent(eventStore: store)
    event.title = title
    event.startDate = start
    event.endDate = end
    event.location = location
    event.notes = notes
    event.calendar = calendar
    try store.save(event, span: .thisEvent)
  }

  static func upcoming(limit: Int = 3, withinDays days: Int = 7,
                       calendarIdentifiers: [String]? = nil) async -> [UpcomingMeeting] {
    let store = EKEventStore()
    let now = Date()
    guard let end = Calendar.current.date(byAdding: .day, value: days, to: now) else { return [] }
    let calendars: [EKCalendar]? = calendarIdentifiers.map { ids in
      store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }
    let predicate = store.predicateForEvents(withStart: now, end: end, calendars: calendars)
    let events = store.events(matching: predicate)
      .filter { !$0.isAllDay }
      .sorted { $0.startDate < $1.startDate }

    return events.prefix(limit).map { event in
      UpcomingMeeting(
        id: event.eventIdentifier ?? UUID().uuidString,
        title: event.title ?? "会議",
        start: event.startDate,
        end: event.endDate,
        isOnline: hasMeetingLink(event),
        calendarColor: event.calendar?.cgColor.map { Color(cgColor: $0) },
        attendees: attendeeNames(event)
      )
    }
  }


  /// Every timed event on the current day, including ones that already ended,
  /// so Home can say how much of today is finished.
  static func todayEvents(calendarIdentifiers: [String]? = nil) async -> [UpcomingMeeting] {
    guard access == .granted else { return [] }
    let store = EKEventStore()
    let calendar = Calendar.current
    let start = calendar.startOfDay(for: .now)
    guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
    let calendars: [EKCalendar]? = calendarIdentifiers.map { ids in
      store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }
    let predicate = store.predicateForEvents(withStart: start, end: end, calendars: calendars)
    return store.events(matching: predicate)
      .filter { !$0.isAllDay }
      .sorted { $0.startDate < $1.startDate }
      .map { event in
        UpcomingMeeting(
          id: event.eventIdentifier ?? UUID().uuidString,
          title: event.title ?? "会議",
          start: event.startDate,
          end: event.endDate,
          isOnline: hasMeetingLink(event),
          calendarColor: event.calendar?.cgColor.map { Color(cgColor: $0) },
          attendees: attendeeNames(event)
        )
      }
  }

  /// Recurring series in the coming weeks, one row per series rather than one
  /// per occurrence. Used when a folder adopts a regular meeting manually.
  static func recurringSeries(limit: Int = 20, withinDays days: Int = 60) -> [UpcomingCalendarSeries] {
    guard access == .granted else { return [] }
    let store = EKEventStore()
    let now = Date()
    guard let end = Calendar.current.date(byAdding: .day, value: days, to: now) else { return [] }
    let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
    let events = store.events(matching: predicate)
      .filter { !$0.isAllDay && $0.hasRecurrenceRules }
      .sorted { $0.startDate < $1.startDate }

    var seen: Set<String> = []
    var result: [UpcomingCalendarSeries] = []
    for event in events {
      guard let external = event.calendarItemExternalIdentifier?
        .trimmingCharacters(in: .whitespacesAndNewlines), !external.isEmpty,
        !seen.contains(external) else { continue }
      seen.insert(external)
      result.append(
        UpcomingCalendarSeries(
          id: external,
          title: event.title ?? "会議",
          nextStart: event.startDate,
          recurrenceSummary: event.recurrenceRules?.first.flatMap(recurrenceSummary),
          calendarIdentifier: event.calendar?.calendarIdentifier,
          externalIdentifier: external
        )
      )
      if result.count >= limit { break }
    }
    return result
  }

  /// Up to three names, enough to tell two meetings with the same title apart
  /// without turning the card into an attendee list.
  private static func attendeeNames(_ event: EKEvent) -> [String] {
    (event.attendees ?? [])
      .compactMap { $0.name?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty }
      .prefix(3)
      .map { $0 }
  }

  /// Everyone invited to one event, except the person who holds the phone.
  /// Read when it is needed; the names are not stored.
  static func invitedNames(forEventID id: String) -> [String] {
    guard access == .granted, let event = EKEventStore().event(withIdentifier: id) else { return [] }
    return (event.attendees ?? [])
      .filter { !$0.isCurrentUser }
      .compactMap { $0.name?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .filter { !$0.isEmpty && !$0.contains("@") }
  }

  private static let meetingHosts = ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com", "webex.com"]

  private static func hasMeetingLink(_ event: EKEvent) -> Bool {
    let text = [event.url?.absoluteString, event.location, event.notes]
      .compactMap { $0?.lowercased() }
      .joined(separator: " ")
    return meetingHosts.contains { text.contains($0) }
  }

  /// The events that overlap one day, for the journal. Read on every display, so
  /// the calendar stays the source of truth and nothing is stored twice. Reading
  /// is done off the main actor, since EventKit can be slow.
  static func events(on day: Date, calendarIdentifiers: [String]? = nil) async -> [JournalCalendarEvent] {
    guard access == .granted else { return [] }
    #if DEBUG
    if DebugUIPreview.isRequested("journal-calendar-event") {
      let calendar = Calendar.current
      let start = calendar.startOfDay(for: day)
      guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
      return previewJournalEvents(from: start, to: end)
    }
    #endif
    return await Task.detached(priority: .userInitiated) { () -> [JournalCalendarEvent] in
      readEvents(on: day, calendarIdentifiers: calendarIdentifiers)
    }.value
  }

  /// Events overlapping a range, used by a journal period question. Only the
  /// calendar lookup happens off the main actor; the range is clamped the same
  /// way as a single day.
  static func events(in interval: DateInterval, calendarIdentifiers: [String]? = nil) async -> [JournalCalendarEvent] {
    guard access == .granted, interval.end > interval.start else { return [] }
    #if DEBUG
    if DebugUIPreview.isRequested("journal-calendar-event") {
      return previewJournalEvents(from: interval.start, to: interval.end)
    }
    #endif
    return await Task.detached(priority: .userInitiated) { () -> [JournalCalendarEvent] in
      readEvents(from: interval.start, to: interval.end, calendarIdentifiers: calendarIdentifiers)
    }.value
  }

  #if DEBUG
  /// Deterministic one-event calendar fixture for the journal approval E2E.
  private static func previewJournalEvents(from start: Date, to end: Date) -> [JournalCalendarEvent] {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    guard let eventStart = calendar.date(bySettingHour: 13, minute: 0, second: 0, of: today),
          let eventEnd = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today),
          eventStart < end, eventEnd > start else { return [] }
    return [JournalCalendarEvent(eventIdentifier: "preview-journal-event", start: eventStart, end: eventEnd,
      title: "開発定例", isAllDay: false, calendarTitle: "プレビュー", calendarColor: nil, location: nil)]
  }
  #endif

  private static func readEvents(on day: Date, calendarIdentifiers: [String]?) -> [JournalCalendarEvent] {
    let calendar = Calendar.current
    let dayStart = calendar.startOfDay(for: day)
    guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return [] }
    // Start the lookup a day early so an event that began before midnight but
    // reaches into this day is found.
    let lookupStart = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart
    let lookupEnd = calendar.date(byAdding: .day, value: 1, to: dayEnd) ?? dayEnd
    return readEvents(lookupStart: lookupStart, lookupEnd: lookupEnd,
                      visibleStart: dayStart, visibleEnd: dayEnd,
                      calendarIdentifiers: calendarIdentifiers)
  }

  private static func readEvents(from start: Date, to end: Date, calendarIdentifiers: [String]?) -> [JournalCalendarEvent] {
    let calendar = Calendar.current
    guard let lookupStart = calendar.date(byAdding: .day, value: -1, to: start),
          let lookupEnd = calendar.date(byAdding: .day, value: 1, to: end) else { return [] }
    return readEvents(lookupStart: lookupStart, lookupEnd: lookupEnd,
                      visibleStart: start, visibleEnd: end,
                      calendarIdentifiers: calendarIdentifiers)
  }

  private static func readEvents(lookupStart: Date, lookupEnd: Date,
                                 visibleStart: Date, visibleEnd: Date,
                                 calendarIdentifiers: [String]?) -> [JournalCalendarEvent] {
    let store = EKEventStore()
    let calendars: [EKCalendar]? = calendarIdentifiers.map { ids in
      store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }
    let predicate = store.predicateForEvents(withStart: lookupStart, end: lookupEnd, calendars: calendars)

    return store.events(matching: predicate)
      .filter { $0.startDate < visibleEnd && $0.endDate > visibleStart }
      .sorted { $0.startDate < $1.startDate }
      .compactMap { event in
        guard let identifier = event.eventIdentifier, let sourceCalendar = event.calendar else { return nil }
        return JournalCalendarEvent(
          eventIdentifier: identifier,
          start: event.startDate,
          end: event.endDate,
          title: event.title ?? "予定",
          isAllDay: event.isAllDay,
          calendarTitle: sourceCalendar.title,
          calendarColor: sourceCalendar.cgColor.flatMap { Color(cgColor: $0) },
          location: event.location,
          allowsEditing: allowsEditing(event),
          calendarIdentifier: sourceCalendar.calendarIdentifier
        )
      }
  }

  /// The stable identity of one calendar series. A recurring event's
  /// `eventIdentifier` changes with every occurrence and with some edits, so it
  /// cannot link next week's recording to this week's folder; the external
  /// identifier is shared by the whole series and survives launches.
  static func series(forEventID eventID: String) -> CalendarEventSeries? {
    guard access == .granted, !eventID.isEmpty else { return nil }
    let store = EKEventStore()
    guard let event = store.event(withIdentifier: eventID) else { return nil }
    guard let external = event.calendarItemExternalIdentifier?
      .trimmingCharacters(in: .whitespacesAndNewlines), !external.isEmpty else { return nil }
    return CalendarEventSeries(
      externalIdentifier: external,
      calendarIdentifier: event.calendar?.calendarIdentifier,
      title: event.title ?? "会議",
      isRecurring: event.hasRecurrenceRules,
      recurrenceSummary: event.recurrenceRules?.first.flatMap(recurrenceSummary)
    )
  }

  private static func recurrenceSummary(_ rule: EKRecurrenceRule) -> String? {
    let interval = max(rule.interval, 1)
    let unit: String
    switch rule.frequency {
    case .daily: unit = "日"
    case .weekly: unit = "週"
    case .monthly: unit = "か月"
    case .yearly: unit = "年"
    @unknown default: return nil
    }
    return interval == 1 ? "毎\(unit)" : "\(interval)\(unit)ごと"
  }
}


