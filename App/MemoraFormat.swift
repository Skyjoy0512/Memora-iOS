import Foundation

enum MemoraFormat {
  static func documentDate(_ date: Date) -> String { documentDateFormatter.string(from: date) }

  static func duration(_ interval: TimeInterval) -> String {
    let totalSeconds = max(0, Int(interval))
    let hours = totalSeconds / 3_600
    let minutes = (totalSeconds % 3_600) / 60
    let seconds = totalSeconds % 60
    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%02d:%02d", minutes, seconds)
  }

  /// A recording length as a list reads it: minutes, or hours and minutes.
  /// The transport keeps `duration`'s clock form.
  static func durationLabel(_ interval: TimeInterval) -> String {
    let totalSeconds = max(0, Int(interval))
    if totalSeconds < 60 { return "1分未満" }
    let totalMinutes = totalSeconds / 60
    let hours = totalMinutes / 60
    let minutes = totalMinutes % 60
    if hours > 0 {
      return minutes > 0 ? "\(hours)時間\(minutes)分" : "\(hours)時間"
    }
    return "\(minutes)分"
  }

  static func relativeDate(_ date: Date) -> String {
    relativeFormatter.localizedString(for: date, relativeTo: .now)
  }

  static func dueDate(_ date: Date) -> String {
    dueDateFormatter.string(from: date)
  }

  static func meetingDate(_ date: Date) -> String {
    meetingDateFormatter.string(from: date)
  }

  /// Home's meeting-note row shows only the start time; the date is the
  /// section header above the row.
  static func meetingTime(_ date: Date) -> String {
    meetingTimeFormatter.string(from: date)
  }

  /// Display date and time: `11月20日(金) 9:45`, with the year only when the
  /// date is not in the current year.
  static func dateTime(_ date: Date) -> String {
    let calendar = Calendar(identifier: .gregorian)
    let currentYear = calendar.component(.year, from: .now)
    let year = calendar.component(.year, from: date)
    let value = meetingDateFormatter.string(from: date)
    return year == currentYear ? value : "\(year)年\(value)"
  }

  /// The Journal's month heading, in the same Japanese the interface speaks.
  static func monthTitle(_ date: Date) -> String {
    monthTitleFormatter.string(from: date)
  }

  static func shortDate(_ date: Date) -> String {
    shortDateFormatter.string(from: date)
  }

  static func longDate(_ date: Date) -> String {
    longDateFormatter.string(from: date)
  }

  static func weekdaySymbol(_ date: Date) -> String {
    weekdayFormatter.string(from: date)
  }

  private static let locale = Locale(identifier: "ja_JP")

  private static let relativeFormatter: RelativeDateTimeFormatter = {
    let formatter = RelativeDateTimeFormatter()
    formatter.locale = locale
    formatter.unitsStyle = .short
    return formatter
  }()

  private static let documentDateFormatter = dateFormatter(template: "y年M月d日")
  private static let dueDateFormatter = dateFormatter(template: "M月d日(E)")
  private static let meetingDateFormatter = dateFormatter(template: "M月d日(E) H:mm")
  private static let meetingTimeFormatter = dateFormatter(template: "H:mm")
  private static let monthTitleFormatter = dateFormatter(template: "yMMMM")
  private static let shortDateFormatter = dateFormatter(template: "M月d日")
  private static let longDateFormatter = dateFormatter(template: "y年M月d日EEEE")
  private static let weekdayFormatter = dateFormatter(template: "EEE")

  private static func dateFormatter(template: String) -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.setLocalizedDateFormatFromTemplate(template)
    return formatter
  }
}
