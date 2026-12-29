import Foundation

/// The journal's working copy of one day: the timeline builder's result with
/// the person's visibility choices applied. It never invents an item.
struct JournalDigest {
  struct Face: Identifiable, Hashable {
    var id: String
    var name: String
    var photoData: Data?
  }

  /// The records the journal is allowed to show. Every day, week, month,
  /// recap, shared text and evening card reads its input from here, so a
  /// hidden record or a switched-off kind cannot leak back in through another
  /// summary.
  struct Visible {
    var meetings: [Meeting]
    var entries: [LifeLogEntry]
    var tasks: [MemoraTask]
    var events: [JournalCalendarEvent]
  }

  var items: [JournalTimelineItem]
  var allDayEvents: [JournalCalendarEvent]

  static func visible(
    meetings: [Meeting],
    entries: [LifeLogEntry],
    tasks: [MemoraTask],
    events: [JournalCalendarEvent],
    includeRecordings: Bool = true,
    includeCalendar: Bool = true,
    includePhotos: Bool = true,
    hiddenIDs: Set<String> = []
  ) -> Visible {
    var hiddenMeetingIDs = Set<UUID>()
    for id in hiddenIDs {
      if id.hasPrefix("record-"), let value = UUID(uuidString: String(id.dropFirst("record-".count))) {
        hiddenMeetingIDs.insert(value)
      } else if id.hasPrefix("entry-"), let value = UUID(uuidString: String(id.dropFirst("entry-".count))) {
        hiddenMeetingIDs.insert(value)
        if let entry = entries.first(where: { $0.id == value }), let meetingID = entry.meetingID {
          hiddenMeetingIDs.insert(meetingID)
        }
      } else if id.hasPrefix("event-") {
        if let event = events.first(where: { "event-\($0.id)" == id }),
           let meetingID = event.meetingID {
          hiddenMeetingIDs.insert(meetingID)
        }
      } else if let value = UUID(uuidString: id) {
        hiddenMeetingIDs.insert(value)
      }
    }

    let visibleMeetings = includeRecordings ? meetings.filter { meeting in
      !hiddenMeetingIDs.contains(meeting.id)
    } : []
    let visibleEntries = entries.filter { entry in
      if hiddenIDs.contains("entry-\(entry.id.uuidString)") { return false }
      if hiddenIDs.contains("record-\(entry.id.uuidString)") { return false }
      if entry.kind == .photo && !includePhotos { return false }
      if let meetingID = entry.meetingID {
        if !includeRecordings { return false }
        if hiddenMeetingIDs.contains(meetingID) { return false }
      }
      return true
    }
    let visibleEvents = includeCalendar ? events.filter { event in
      if hiddenIDs.contains("event-\(event.id)") { return false }
      if let meetingID = event.meetingID, hiddenMeetingIDs.contains(meetingID) { return false }
      return true
    } : []
    let visibleTasks = tasks.filter { task in
      !hiddenIDs.contains("completedTask-\(task.id.uuidString)")
    }
    return Visible(meetings: visibleMeetings, entries: visibleEntries,
                   tasks: visibleTasks, events: visibleEvents)
  }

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
    let visible = Self.visible(
      meetings: meetings,
      entries: entries,
      tasks: tasks,
      events: events,
      includeRecordings: includeRecordings,
      includeCalendar: includeCalendar,
      includePhotos: includePhotos,
      hiddenIDs: hiddenIDs
    )
    let result = JournalTimelineBuilder.build(
      day: day,
      entries: visible.entries,
      events: visible.events,
      meetings: visible.meetings,
      tasks: visible.tasks,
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
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600),
          tone: model.tone(for: meeting)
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
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600),
          tone: model.tone(for: meeting)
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
          endHour: min(24, startHour + CGFloat(meeting.duration) / 3600),
          tone: model.tone(for: meeting)
        ))
      default:
        break
      }
    }
    return talks
  }

  /// A transcript label such as 話者1 is a placeholder, not a person's name.
  static func isGenericSpeakerName(_ name: String) -> Bool {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return true }
    return trimmed.range(of: "^話者[0-9０-９]+$", options: .regularExpression) != nil
  }

  static func realSpeakerName(_ name: String) -> String? {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty, !isGenericSpeakerName(trimmed) else { return nil }
    return trimmed
  }

  /// The faces that can be shown for a set of items. Only people who are
  /// really known appear: tagged people first, then named transcript speakers.
  /// A title or a generic 話者N label never becomes a face.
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
    func add(speakerName: String) {
      guard let name = realSpeakerName(speakerName) else { return }
      let person = model.people.first { $0.name == name }
      add(name: person?.name ?? name, photoData: person?.photoData)
    }
    func add(meeting: Meeting) {
      let people = (meeting.participantIDs ?? []).compactMap { model.person(id: $0) }
      if !people.isEmpty {
        for person in people {
          add(name: person.name, photoData: person.photoData)
        }
        return
      }
      var seenSpeakers: Set<String> = []
      for segment in meeting.transcript {
        guard let name = realSpeakerName(segment.speaker), seenSpeakers.insert(name).inserted else { continue }
        add(speakerName: name)
        if result.count >= limit { break }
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
        }
      default:
        break
      }
    }
    return result
  }
}
