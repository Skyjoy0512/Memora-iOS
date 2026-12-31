import Foundation

/// "1月15日" and "1/15" as a month and a day; anything else stays as said.
struct SummaryDateParts: Equatable, Sendable {
  var month: String?
  var day: String
  /// "1/15", for a place whose heading is already used by the subject.
  var short: String

  init(_ text: String) {
    let folded = text.precomposedStringWithCompatibilityMapping.trimmingCharacters(in: .whitespacesAndNewlines)
    for pattern in [#"^([0-9]{1,2})月([0-9]{1,2})日(?:\([月火水木金土日]\))?$"#, #"^([0-9]{1,2})/([0-9]{1,2})(?:\([月火水木金土日]\))?$"#,
                    #"^[0-9]{4}-([0-9]{2})-([0-9]{2})$"#] {
      guard let expression = try? NSRegularExpression(pattern: pattern),
            let match = expression.firstMatch(in: folded, range: NSRange(folded.startIndex..., in: folded)),
            let first = Range(match.range(at: 1), in: folded), let second = Range(match.range(at: 2), in: folded),
            let month = Int(folded[first]), let day = Int(folded[second]),
            (1...12).contains(month), (1...31).contains(day) else { continue }
      self.month = "\(month)月"
      self.day = "\(day)"
      short = "\(month)/\(day)"
      return
    }
    month = nil
    day = folded
    short = folded
  }
}
