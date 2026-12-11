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

  static func upcoming(limit: Int = 3, withinDays days: Int = 7) async -> [UpcomingMeeting] {
    let store = EKEventStore()
    let now = Date()
    guard let end = Calendar.current.date(byAdding: .day, value: days, to: now) else { return [] }

    let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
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
    return await Task.detached(priority: .userInitiated) { () -> [JournalCalendarEvent] in
      readEvents(on: day, calendarIdentifiers: calendarIdentifiers)
    }.value
  }

  private static func readEvents(on day: Date, calendarIdentifiers: [String]?) -> [JournalCalendarEvent] {
    let calendar = Calendar.current
    let dayStart = calendar.startOfDay(for: day)
    guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return [] }

    let store = EKEventStore()
    let calendars: [EKCalendar]? = calendarIdentifiers.map { ids in
      store.calendars(for: .event).filter { ids.contains($0.calendarIdentifier) }
    }
    // Start the lookup a day early so an event that began before midnight but
    // reaches into this day is found.
    let lookupStart = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart
    let lookupEnd = calendar.date(byAdding: .day, value: 1, to: dayEnd) ?? dayEnd
    let predicate = store.predicateForEvents(withStart: lookupStart, end: lookupEnd, calendars: calendars)

    return store.events(matching: predicate)
      .filter { $0.startDate < dayEnd && $0.endDate > dayStart }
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

/// What a calendar series is called when a rule needs to describe it.
struct CalendarEventSeries: Equatable, Sendable {
  var externalIdentifier: String
  var calendarIdentifier: String?
  var title: String
  var isRecurring: Bool
  var recurrenceSummary: String?
}

