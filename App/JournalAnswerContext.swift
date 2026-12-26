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

  var isEmpty: Bool {
    meetings.isEmpty && entries.isEmpty && tasks.isEmpty && events.isEmpty
  }

  /// Renders notes, photos, completed tasks and calendar events for the prompt.
  /// Only the event title and time are kept; location and notes never leave the
  /// device. Returns at most `budget` characters.
  func rendered(budget: Int) -> String {
    guard budget > 0, !isEmpty else { return "" }
    var dated: [(date: Date, line: String)] = []
    for entry in entries where entry.kind != .location {
      let body = entry.summary.trimmingCharacters(in: .whitespacesAndNewlines)
      var line = "\(Self.stamp(entry.occurredAt)) \(entry.kind.label)「\(entry.title)」"
      if !body.isEmpty {
        let clipped = body.count > 600 ? String(body.prefix(600)) + "…" : body
        line += ": " + clipped
      }
      dated.append((entry.occurredAt, line))
    }
    for task in tasks {
      guard let completedAt = task.completedAt else { continue }
      dated.append((completedAt, "\(Self.stamp(completedAt)) 完了タスク「\(task.title)」"))
    }
    for event in events {
      dated.append((event.start, Self.eventLine(event)))
    }
    dated.sort { lhs, rhs in
      if lhs.date != rhs.date { return lhs.date < rhs.date }
      return lhs.line < rhs.line
    }

    let header = "ジャーナル（\(period.scopeLabel)の記録）:"
    var lines = [header]
    var used = header.count
    for item in dated {
      let cost = item.line.count + 1
      if used + cost <= budget {
        lines.append(item.line)
        used += cost
      } else if used + 1 < budget {
        let remaining = budget - used - 1
        if remaining > 12 {
          lines.append(String(item.line.prefix(remaining - 1)) + "…")
        }
        break
      } else {
        break
      }
    }
    return String(lines.joined(separator: "\n").prefix(budget))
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
