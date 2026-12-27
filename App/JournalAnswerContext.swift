import Foundation

/// The journal records a question over one day, week or month may use. Built
/// from the same visibility rules as the journal screens, so hidden records and
/// switched-off kinds never reach the model.
struct JournalAnswerContext {
  struct Visibility: Equatable {
    var includeRecordings: Bool
    var includeCalendar: Bool
    var includePhotos: Bool
    var hiddenIDs: Set<String>
    var calendarIDs: [String]?

    static func current(defaults: UserDefaults = .standard) -> Visibility {
      func flag(_ key: String) -> Bool {
        (defaults.object(forKey: key) as? Bool) ?? true
      }
      return Visibility(
        includeRecordings: flag(JournalPreferences.includeRecordingsKey),
        includeCalendar: flag(JournalPreferences.includeCalendarKey),
        includePhotos: flag(JournalPreferences.includePhotosKey),
        hiddenIDs: JournalPreferences.ids(from: defaults.string(forKey: JournalPreferences.hiddenIDsKey) ?? ""),
        calendarIDs: JournalDigest.calendarIdentifiers(defaults.string(forKey: "memora.journal.calendarIDs") ?? "")
      )
    }
  }

  var period: JournalQueryPeriod
  var meetings: [Meeting]
  var entries: [LifeLogEntry]
  var tasks: [MemoraTask]
  var events: [JournalCalendarEvent]
  var visibility: Visibility
  var calendarRevision: UUID
  var calendarConsentGranted: Bool

  /// The cloud calendar share sheet promises at most 30 events; keep that
  /// promise here rather than asking for consent to send more than it names.
  static let maximumCalendarEvents = 30

  static func calendarEventsForAnswer(_ events: [JournalCalendarEvent]) -> [JournalCalendarEvent] {
    Array(events.prefix(maximumCalendarEvents))
  }

  var isEmpty: Bool {
    meetings.isEmpty && entries.isEmpty && tasks.isEmpty && events.isEmpty
  }

  struct Rendering {
    var text: String
    var omittedCount: Int
    var isPartial: Bool { omittedCount > 0 }
  }

  /// Renders notes, photos, completed tasks and calendar events for the prompt.
  /// Only the event title and time are kept; location and notes never leave the
  /// device. Question-matching lines win the budget first; what remains is
  /// picked across days in turn so one end of a week or month cannot crowd out
  /// the rest. Returns at most `budget` characters and the number left out.
  func rendered(budget: Int, matching words: [String] = []) -> Rendering {
    guard budget > 0, !isEmpty else { return Rendering(text: "", omittedCount: 0) }
    struct DatedLine {
      var date: Date
      var line: String
      var score: Int
    }
    var dated: [DatedLine] = []
    for entry in entries where entry.kind != .location {
      let body = entry.summary.trimmingCharacters(in: .whitespacesAndNewlines)
      var line = "\(Self.stamp(entry.occurredAt)) \(entry.kind.label)「\(entry.title)」"
      if !body.isEmpty {
        let clipped = body.count > 600 ? String(body.prefix(600)) + "…" : body
        line += ": " + clipped
      }
      let searchable = entry.title + " " + body
      let score = words.reduce(0) { $0 + (searchable.localizedCaseInsensitiveContains($1) ? 1 : 0) }
      dated.append(DatedLine(date: entry.occurredAt, line: line, score: score))
    }
    for task in tasks {
      guard let completedAt = task.completedAt else { continue }
      let score = words.reduce(0) { $0 + (task.title.localizedCaseInsensitiveContains($1) ? 1 : 0) }
      dated.append(DatedLine(date: completedAt,
        line: "\(Self.stamp(completedAt)) 完了タスク「\(task.title)」", score: score))
    }
    for event in events {
      let score = words.reduce(0) { $0 + (event.title.localizedCaseInsensitiveContains($1) ? 1 : 0) }
      dated.append(DatedLine(date: event.start, line: Self.eventLine(event), score: score))
    }
    dated.sort { lhs, rhs in
      if lhs.date != rhs.date { return lhs.date < rhs.date }
      return lhs.line < rhs.line
    }

    let header = "ジャーナル（\(period.scopeLabel)の記録）:"
    var used = header.count
    var chosen: [DatedLine] = []
    func cost(_ item: DatedLine) -> Int { item.line.count + 1 }

    // Explicit question matches come first, strongest match and oldest first.
    let matched = dated.filter { $0.score > 0 }.sorted { lhs, rhs in
      if lhs.score != rhs.score { return lhs.score > rhs.score }
      if lhs.date != rhs.date { return lhs.date < rhs.date }
      return lhs.line < rhs.line
    }
    for item in matched where used + cost(item) <= budget {
      chosen.append(item)
      used += cost(item)
    }

    // Everything else is chosen round-robin across days, so a day at one end
    // cannot fill the budget before later days are read.
    let calendar = Calendar.current
    var unmatchedByDay: [Date: [DatedLine]] = [:]
    for item in dated where item.score == 0 {
      unmatchedByDay[calendar.startOfDay(for: item.date), default: []].append(item)
    }
    let days = unmatchedByDay.keys.sorted()
    let queues = days.map { day in
      (unmatchedByDay[day] ?? []).sorted { lhs, rhs in
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        return lhs.line < rhs.line
      }
    }
    var offsets = [Int](repeating: 0, count: queues.count)
    var addedThisRound = true
    while addedThisRound {
      addedThisRound = false
      for dayIndex in queues.indices {
        while offsets[dayIndex] < queues[dayIndex].count {
          let item = queues[dayIndex][offsets[dayIndex]]
          offsets[dayIndex] += 1
          guard used + cost(item) <= budget else { continue }
          chosen.append(item)
          used += cost(item)
          addedThisRound = true
          break
        }
      }
    }

    chosen.sort { lhs, rhs in
      if lhs.date != rhs.date { return lhs.date < rhs.date }
      return lhs.line < rhs.line
    }
    let lines = [header] + chosen.map(\.line)
    let text = String(lines.joined(separator: "\n").prefix(budget))
    return Rendering(text: text, omittedCount: dated.count - chosen.count)
  }

  func rendered(budget: Int) -> String {
    rendered(budget: budget, matching: []).text
  }

  /// The target line on the consent card, matching the read_calendar wording.
  static func calendarTargetLine(for period: JournalQueryPeriod) -> String {
    let calendar = Calendar.current
    let interval = period.interval(calendar: calendar)
    func dayText(_ date: Date) -> String {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "en_US_POSIX")
      formatter.calendar = calendar
      formatter.dateFormat = "yyyy-MM-dd"
      return formatter.string(from: date)
    }
    switch period.mode {
    case .day:
      return "対象日: " + dayText(period.date)
    case .week, .month:
      let last = calendar.date(byAdding: .day, value: -1, to: interval.end) ?? interval.end
      return "対象期間: " + dayText(interval.start) + "〜" + dayText(last)
    }
  }

  private static func stamp(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "ja_JP")
    formatter.calendar = .current
    formatter.dateFormat = "M月d日 HH:mm"
    return formatter.string(from: date)
  }

  private static func eventLine(_ event: JournalCalendarEvent) -> String {
    let calendar = Calendar.current
    let start = stamp(event.start)
    if event.isAllDay {
      return "\(calendar.startOfDay(for: event.start).formatted(.dateTime.month().day().locale(Locale(identifier: "ja_JP")))) 終日 予定「\(event.title)」"
    }
    let timeFormatter = DateFormatter()
    timeFormatter.locale = Locale(identifier: "ja_JP")
    timeFormatter.calendar = calendar
    timeFormatter.dateFormat = "HH:mm"
    if calendar.isDate(event.start, inSameDayAs: event.end) {
      return "\(start)〜\(timeFormatter.string(from: event.end)) 予定「\(event.title)」"
    }
    return "\(start)〜\(stamp(event.end)) 予定「\(event.title)」"
  }
}
