import Foundation

/// Dates on the record and summary screens. Static formatters keep scrolling
/// transcripts from building a formatter for every row.
enum MinutesDateFormat {
  private static let locale = Locale(identifier: "ja_JP")

  private static let shortDateTimeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.setLocalizedDateFormatFromTemplate("M/d(E) H:mm")
    return formatter
  }()

  private static let timeFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.setLocalizedDateFormatFromTemplate("H:mm")
    return formatter
  }()

  private static let shortDateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = locale
    formatter.setLocalizedDateFormatFromTemplate("M/d(E)")
    return formatter
  }()

  static func shortDate(_ date: Date) -> String {
    shortDateFormatter.string(from: date)
  }

  static func shortDateTime(_ date: Date) -> String {
    shortDateTimeFormatter.string(from: date)
  }

  static func time(_ date: Date) -> String {
    timeFormatter.string(from: date)
  }

  /// Clock form for transcript and playback rows: no leading zero on minutes,
  /// matching the design's 「0:00」「16:04」「48:12」.
  static func clock(_ interval: TimeInterval) -> String {
    let total = max(0, Int(interval))
    let hours = total / 3_600
    let minutes = (total % 3_600) / 60
    let seconds = total % 60
    if hours > 0 {
      return String(format: "%d:%02d:%02d", hours, minutes, seconds)
    }
    return String(format: "%d:%02d", minutes, seconds)
  }

  /// Today reads as 「今日 19:00」; another day keeps its short date.
  static func relativeOrShortDateTime(_ date: Date) -> String {
    if Calendar.current.isDateInToday(date) {
      return "今日 \(time(date))"
    }
    return shortDateTime(date)
  }
}
