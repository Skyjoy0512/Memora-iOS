import Foundation

/// The weeks of one month, Sunday first, with empty places before the first.
enum SummaryMonthGrid {
  static func parts(_ text: String) -> (year: Int, month: Int, day: Int)? {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
    return (parts[0], parts[1], parts[2])
  }

  static func make(year: Int, month: Int) -> [[Int?]] {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
    guard let first = calendar.date(from: DateComponents(year: year, month: month, day: 1, hour: 12)),
          let days = calendar.range(of: .day, in: .month, for: first) else { return [] }
    let lead = calendar.component(.weekday, from: first) - 1
    var cells: [Int?] = Array(repeating: nil, count: lead) + days.map { Optional($0) }
    while cells.count % 7 != 0 { cells.append(nil) }
    return stride(from: 0, to: cells.count, by: 7).map { Array(cells[$0..<($0 + 7)]) }
  }
}
