import Foundation

/// The journal's working copy of one day: the timeline builder's result with
/// the person's visibility choices applied. It never invents an item.
struct JournalDigest {
  struct Face: Identifiable, Hashable {
    var id: String
    var name: String
    var photoData: Data?
  }

  var items: [JournalTimelineItem]
  var allDayEvents: [JournalCalendarEvent]

  static func build(
    day: Date,
    events: [JournalCalendarEvent],
    entries: [LifeLogEntry],
    meetings: [Meeting],
    tasks: [MemoraTask],
    now: Date = .now,
    calendar: Calendar = .current,
    includeRecordings: Bool = true,
    includeCalendar: Bool = true,
    includePhotos: Bool = true,
    hiddenIDs: Set<String> = []
  ) -> JournalDigest {
    let result = JournalTimelineBuilder.build(
      day: day,
      entries: includePhotos ? entries : entries.filter { $0.kind != .photo },
      events: includeCalendar ? events : [],
      meetings: meetings,
      tasks: tasks,
      now: now,
      calendar: calendar
    )
    let visibleItems = result.items.filter { item in
      guard !hiddenIDs.contains(item.id) else { return false }
      switch item {
      case .record:
        return includeRecordings
      case .calendarEvent:
        return includeCalendar
      case .entry(let entry):
        if entry.meetingID != nil && !includeRecordings { return false }
        return true
      default:
        return true
      }
    }
    let visibleAllDay = result.allDayEvents.filter {
      includeCalendar && !hiddenIDs.contains("event-\($0.id)")
    }
    return JournalDigest(items: visibleItems, allDayEvents: visibleAllDay)
  }

  /// The calendar identifiers chosen in the existing calendar selection.
  static func calendarIdentifiers(_ stored: String) -> [String]? {
    let ids = stored.split(separator: "\n").map(String.init)
    return ids.isEmpty ? nil : ids
  }

  /// Recordings on one day, for the small line in the week strip and month.
  static func talkDurations(on day: Date, meetings: [Meeting], calendar: Calendar = .current) -> [TimeInterval] {
    meetings
      .filter { calendar.isDate($0.createdAt, inSameDayAs: day) }
      .map(\.duration)
      .filter { $0 > 0 }
  }

  static func talkHours(on day: Date, meetings: [Meeting], calendar: Calendar = .current) -> [(start: CGFloat, end: CGFloat)] {
    meetings
      .filter { calendar.isDate($0.createdAt, inSameDayAs: day) }
      .map { meeting in
        let start = JournalDayLinePlan.hour(meeting.createdAt, calendar: calendar)
        let hours = max(CGFloat(meeting.duration) / 3600, 0.2)
        return (start, min(24, start + hours))
      }
  }

  /// The spoken stretches of a day's visible timeline, for the timed lines.
  @MainActor
  static func timedTalks(
    from items: [JournalTimelineItem],
    model: MemoraModel,
    day: Date,
    now: Date,
    calendar: Calendar = .current
  ) -> [JournalDayLinePlan.TimedTalk] {
    let dayStart = calendar.startOfDay(for: day)
    var talks: [JournalDayLinePlan.TimedTalk] = []
    for item in items {
      switch item {
      case .record(let meeting):
        guard meeting.duration > 0 else { continue }
        let start = meeting.createdAt
        let startHour = JournalDayLinePlan.hour(start, calendar: calendar)
        talks.append(.init(
          id: item.id,
          title: meeting.displayTitle,
          time: JournalDayLinePlan.clock(start),
          startHour: startHour,
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600)
        ))
      case .calendarEvent(let event):
        guard let meetingID = event.meetingID, let meeting = model.meeting(id: meetingID),
              meeting.duration > 0, !event.isAllDay else { continue }
        let start = max(event.start, dayStart)
        let startHour = JournalDayLinePlan.hour(start, calendar: calendar)
        talks.append(.init(
          id: item.id,
          title: event.title,
          time: JournalDayLinePlan.clock(start),
          startHour: startHour,
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600)
        ))
      case .entry(let entry):
        guard let meetingID = entry.meetingID, let meeting = model.meeting(id: meetingID),
              meeting.duration > 0 else { continue }
        let startHour = JournalDayLinePlan.hour(entry.occurredAt, calendar: calendar)
        talks.append(.init(
          id: item.id,
          title: entry.title,
          time: JournalDayLinePlan.clock(entry.occurredAt),
          startHour: startHour,
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600)
        ))
      default:
        break
      }
    }
    return talks
  }

  /// The faces that can be shown for a set of items. Tagged people come first;
  /// when a recording has no tagged person, its title gives it the same face
  /// everywhere in the journal.
  @MainActor
  static func faces(for items: [JournalTimelineItem], model: MemoraModel, limit: Int = 6) -> [Face] {
    var result: [Face] = []
    var seen: Set<String> = []
    func add(name: String, photoData: Data?) {
      let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty, result.count < limit else { return }
      let key = "name-\(trimmed)"
      guard !seen.contains(key) else { return }
      seen.insert(key)
      result.append(Face(id: key, name: trimmed, photoData: photoData))
    }
    func add(meeting: Meeting) {
      let people = (meeting.participantIDs ?? []).compactMap { model.person(id: $0) }
      if people.isEmpty {
        add(name: meeting.displayTitle, photoData: nil)
      } else {
        for person in people {
          add(name: person.name, photoData: person.photoData)
        }
      }
    }
    for item in items {
      guard result.count < limit else { break }
      switch item {
      case .record(let meeting):
        add(meeting: meeting)
      case .calendarEvent(let event):
        if let id = event.meetingID, let meeting = model.meeting(id: id) {
          add(meeting: meeting)
        }
      case .entry(let entry):
        let people = entry.personIDs.compactMap { model.person(id: $0) }
        if !people.isEmpty {
          for person in people {
            add(name: person.name, photoData: person.photoData)
          }
        } else if let id = entry.meetingID, let meeting = model.meeting(id: id) {
          add(meeting: meeting)
        } else if entry.kind == .memo || entry.kind == .photo {
          add(name: entry.title, photoData: nil)
        }
      default:
        break
      }
    }
    return result
  }
}
