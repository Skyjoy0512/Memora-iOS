import Foundation

/// One picture in a summary: a sentence and the few things it shows. The model
/// supplies it as data. A picture that cannot be proven from the record is not
/// drawn, and the words stay.
struct SummaryView: Codable, Hashable, Sendable, Identifiable {
  enum State: String, Codable, Sendable {
    case before, now, rejected, open, done, notSeen, alert
  }

  struct Item: Codable, Hashable, Sendable {
    var label: String?
    var value: String?
    var group: String?
    var number: Double?
    var start: Double?
    var end: Double?
    var unit: String?
    var note: String?
    var state: State?
    var sourceSegmentID: String?
    var quote: String?
  }

  var kind: SummaryViewKind
  /// What happened, in one plain sentence.
  var title: String
  /// The subject in the words used before ("公開の日"), so the same subject can
  /// be followed from one note to the next.
  var topic: String? = nil
  var items: [Item]
  var id: String { kind.rawValue + ":" + title }

  static let maximumViews = 4
  static let titleLimit = 32
  static let labelLimit = 16
  static let valueLimit = 24
  static let quoteValueLimit = 60
}

/// Decides whether a picture may be shown. Every refusal leaves the written
/// summary as it is, so a wrong picture never replaces correct words.
enum SummaryViewValidator {
  struct Source: Sendable {
    var id: String
    var text: String
  }

  enum Refusal: String, Error, Sendable {
    case count, title, tooLong, missingNumber, missingValue, noEvidence, wrongEvidence, unsaidNumber
    case mixedUnits, order, parts, states, date
  }

  /// The first is for the cover, the rest for the body. At most one of a kind,
  /// so two similar pictures never sit on top of each other.
  static func accepted(_ views: [SummaryView], sources: [Source]) -> [SummaryView] {
    var kinds = Set<SummaryViewKind>()
    return views.filter { (try? check($0, sources: sources)) != nil && kinds.insert($0.kind).inserted }
      .prefix(SummaryView.maximumViews).map { view in
        var view = view
        let topic = view.topic?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        view.topic = topic.isEmpty || topic.count > SummaryView.labelLimit || topic.contains("\n") ? nil : topic
        return view
      }
  }

  static func check(_ view: SummaryView, sources: [Source]) throws {
    let rule = view.kind.rule, items = view.items
    guard rule.count.contains(items.count) else { throw Refusal.count }
    let title = view.title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !title.isEmpty, title.count <= SummaryView.titleLimit, !title.contains("\n") else { throw Refusal.title }
    let valueLimit = view.kind == .quote ? SummaryView.quoteValueLimit : SummaryView.valueLimit
    for item in items {
      guard (item.label ?? "").count <= SummaryView.labelLimit, (item.group ?? "").count <= SummaryView.labelLimit,
            (item.value ?? "").count <= valueLimit, (item.note ?? "").count <= SummaryView.valueLimit else { throw Refusal.tooLong }
      if rule.needsNumber, view.kind != .range, item.number?.isFinite != true { throw Refusal.missingNumber }
      for number in [item.number, item.start, item.end].compactMap({ $0 }) where !number.isFinite { throw Refusal.missingNumber }
    }
    try checkShape(view)
    try checkEvidence(view, title: title, sources: sources)
  }

  private static func checkShape(_ view: SummaryView) throws {
    let items = view.items
    func count(_ state: SummaryView.State) -> Int { items.filter { $0.state == state }.count }
    func has(_ text: String?) -> Bool { text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false }
    func sameUnit() throws {
      guard Set(items.map { $0.unit ?? "" }).count == 1 else { throw Refusal.mixedUnits }
    }
    switch view.kind {
    case .dateMoved, .returned, .personChanged:
      guard items.last?.state == .now, count(.now) == 1, items.allSatisfy({ has($0.value) || has($0.label) }) else { throw Refusal.states }
    case .picked:
      guard count(.now) == 1, items.allSatisfy({ has($0.label) || has($0.value) }) else { throw Refusal.states }
    case .stillOpen:
      guard count(.open) == items.count else { throw Refusal.states }
    case .stopped:
      guard count(.rejected) == 1 else { throw Refusal.states }
    case .countChanged:
      try sameUnit()
      guard items[0].state == .before, items[1].state == .now, items[0].number != items[1].number else { throw Refusal.states }
    case .split:
      guard items.first?.state == .before, items.dropFirst().allSatisfy({ $0.state == .now || $0.state == .open }) else { throw Refusal.states }
    case .trend:
      try sameUnit()
      guard items.allSatisfy({ has($0.label) }) else { throw Refusal.missingValue }
    case .breakdown:
      try sameUnit()
      guard items.allSatisfy({ ($0.number ?? 0) > 0 && has($0.label) }) else { throw Refusal.parts }
    case .outOf:
      try sameUnit()
      guard let part = items[0].number, let whole = items[1].number, whole > 0, part >= 0, part <= whole else { throw Refusal.parts }
    case .range:
      guard let start = items[0].start, let end = items[0].end, start < end else { throw Refusal.order }
    case .remaining:
      guard items.allSatisfy({ item in
        guard let rest = item.number, let full = item.end, full > 0 else { return false }
        return rest >= 0 && rest <= full && has(item.label)
      }) else { throw Refusal.parts }
    case .timeBars:
      guard items.allSatisfy({ ($0.start ?? -1) >= 0 && ($0.number ?? 0) > 0 && has($0.label) }) else { throw Refusal.missingNumber }
    case .plannedActual:
      try sameUnit()
      guard items.allSatisfy({ has($0.group) && ["予定", "実際"].contains($0.label ?? "") }) else { throw Refusal.missingValue }
    case .comparison:
      let groups = Set(items.compactMap(\.group)), rows = Set(items.compactMap(\.label))
      // A hole in the table would read as "none" rather than "not said".
      guard (2...4).contains(groups.count), (1...4).contains(rows.count), items.count == groups.count * rows.count,
            items.allSatisfy({ has($0.value) }) else { throw Refusal.parts }
    case .beforeAfter:
      let groups = Dictionary(grouping: items, by: { $0.group ?? "" })
      guard groups.values.allSatisfy({ $0.count == 2 && Set($0.map(\.state)) == [.before, .now] }) else { throw Refusal.states }
    case .prosCons:
      guard items.allSatisfy({ ["良い", "困る"].contains($0.group ?? "") && has($0.value) }) else { throw Refusal.missingValue }
    case .forAgainst:
      guard items.allSatisfy({ ["賛成", "反対", "まだ"].contains($0.group ?? "") && has($0.label) }) else { throw Refusal.missingValue }
    case .monthDates:
      let days = items.compactMap { day($0.label ?? "") }
      guard days.count == items.count, days == days.sorted(), items.allSatisfy({ has($0.value) }) else { throw Refusal.date }
    case .peopleDay:
      guard items.allSatisfy({ has($0.group) && has($0.label) }) else { throw Refusal.missingValue }
    case .checkedSpots:
      // "Fine" has to have been said. A place nobody mentioned is not listed.
      guard items.allSatisfy({ [.done, .alert, .notSeen].contains($0.state) && has($0.label) }) else { throw Refusal.states }
    case .documents:
      guard items.allSatisfy({ [.done, .open].contains($0.state) && has($0.label) }) else { throw Refusal.states }
    case .makes:
      guard count(.before) >= 1, count(.now) >= 1, count(.before) + count(.now) == items.count else { throw Refusal.states }
    case .causeChain:
      guard [.now, .open].contains(items.last?.state) else { throw Refusal.states }
    case .bigNumber, .ingredients, .dayFlow, .steps, .roles, .shares, .wishes, .priority, .flashcards, .quote:
      guard items.allSatisfy({ has($0.value) || has($0.label) || $0.number != nil }) else { throw Refusal.missingValue }
    }
  }

  /// Every item needs its own words from the record, and no figure may appear
  /// that nobody said.
  private static func checkEvidence(_ view: SummaryView, title: String, sources: [Source]) throws {
    let byID = Dictionary(sources.map { ($0.id, normalized($0.text)) }, uniquingKeysWith: { first, _ in first })
    var evidence = ""
    for item in view.items {
      guard let id = item.sourceSegmentID, let quote = item.quote.map(normalized), quote.count >= 2 else { throw Refusal.noEvidence }
      guard let text = byID[id], text.contains(quote) else { throw Refusal.wrongEvidence }
      evidence += "\n" + text
      if view.kind == .quote {
        guard let value = item.value.map(normalized), text.contains(value) else { throw Refusal.wrongEvidence }
      }
    }
    let said = Set(figures(evidence))
    let shown = view.items.flatMap { item -> [String] in
      let text = [item.value, item.note, view.kind == .monthDates ? nil : item.label, item.group].compactMap { $0 }.joined(separator: " ")
      return figures(normalized(text)) + [item.number, view.kind == .timeBars ? nil : item.start, item.end].compactMap { $0 }.map(figure)
    }
    // The title may count the items it shows ("9か所のうち1か所").
    let counts = Set([view.items.count] + Dictionary(grouping: view.items, by: { $0.state }).values.map(\.count))
      .map { figure(Double($0)) }
    guard shown.allSatisfy(said.contains),
          figures(normalized(title)).allSatisfy({ said.contains($0) || counts.contains($0) || shown.contains($0) }) else { throw Refusal.unsaidNumber }
    if view.kind == .monthDates {
      // The month may be implied, the day may not.
      for item in view.items {
        guard let parts = day(item.label ?? "")?.split(separator: "-"), said.contains(String(Int(parts[2]) ?? 0)) else { throw Refusal.date }
      }
    }
  }

  static func normalized(_ text: String) -> String {
    let folded = text.precomposedStringWithCompatibilityMapping
      .filter { !$0.isWhitespace && !"、。,「」『』・".contains($0) }
    return replacingKanjiNumbers(folded)
  }

  /// "三十人" and "30人" are the same figure; "一緒" and "一度" stay words.
  private static func replacingKanjiNumbers(_ text: String) -> String {
    let digits: [Character: Int] = ["一": 1, "二": 2, "三": 3, "四": 4, "五": 5, "六": 6, "七": 7, "八": 8, "九": 9]
    let tens: [Character: Int] = ["十": 10, "百": 100, "千": 1_000]
    let counters = Set("人個本枚回日月年時分円万度階件つ割台歳週倍歩番箱名冊杯匹")
    let characters = Array(text)
    var result = "", index = 0
    while index < characters.count {
      var end = index, total = 0, current = 0
      while end < characters.count, digits[characters[end]] != nil || tens[characters[end]] != nil {
        if let digit = digits[characters[end]] { current = digit }
        else if let ten = tens[characters[end]] { total += max(1, current) * ten; current = 0 }
        end += 1
      }
      if end > index, end < characters.count, counters.contains(characters[end]) || characters[end] == "か" {
        result += String(total + current)
        index = end
      } else if end > index {
        result += String(characters[index..<end])
        index = end
      } else {
        result.append(characters[index])
        index += 1
      }
    }
    return result
  }

  static func figures(_ text: String) -> [String] {
    var found: [String] = [], current = ""
    for character in text + " " {
      if character.isASCII, character.isNumber || (character == "." && !current.isEmpty) { current.append(character) }
      else if !current.isEmpty {
        while current.hasSuffix(".") { current.removeLast() }
        if let value = Double(current) { found.append(figure(value)) }
        current = ""
      }
    }
    return found
  }

  static func figure(_ value: Double) -> String {
    let size = abs(value)
    return size == size.rounded() && size < 1e15 ? String(Int(size)) : String(size)
  }

  private static func day(_ text: String) -> String? {
    let parts = text.split(separator: "-")
    guard parts.count == 3, parts[0].count == 4, let month = Int(parts[1]), let day = Int(parts[2]),
          Int(parts[0]) != nil, (1...12).contains(month), (1...31).contains(day), text.count == 10 else { return nil }
    return text
  }
}
