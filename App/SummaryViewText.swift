import Foundation

/// The same picture in words, for a place that cannot draw it: a mail, a chat,
/// a copied note, a screen reader. It says everything the picture shows.
enum SummaryViewText {
  /// "公開の日は、試した結果を見て決める" and the lines under it.
  static func lines(_ view: SummaryView) -> [String] {
    let items = view.items
    func text(_ item: SummaryView.Item) -> String {
      let amount = item.number.map { figure($0) + (item.unit ?? "") }
      return [item.value ?? amount ?? item.label ?? ""].joined()
    }
    func named(_ item: SummaryView.Item) -> String {
      let amount = item.number.map { figure($0) + (item.unit ?? "") } ?? item.value ?? ""
      let label = item.label ?? ""
      return label.isEmpty || amount.isEmpty ? label + amount : label + " " + amount
    }
    func noted(_ text: String, _ item: SummaryView.Item) -> String {
      guard let note = item.note, !note.isEmpty else { return text }
      return text + "（\(note)）"
    }
    func open(_ item: SummaryView.Item, _ word: String) -> String { item.state == .open ? "（\(word)）" : "" }
    func groups() -> [(String, [SummaryView.Item])] {
      var order: [String] = []
      for group in items.map({ $0.group ?? "" }) where !order.contains(group) { order.append(group) }
      return order.map { name in (name, items.filter { ($0.group ?? "") == name }) }
    }
    func list(_ state: SummaryView.State, _ title: String) -> [String] {
      let found = items.filter { $0.state == state }
      return found.isEmpty ? [] : ["\(title)：" + found.map { noted($0.label ?? text($0), $0) }.joined(separator: "、")]
    }

    switch view.kind {
    case .dateMoved, .countChanged, .returned, .personChanged:
      return [items.map { noted(text($0), $0) }.joined(separator: " → ")]
    case .trend:
      return [items.map(named).joined(separator: " → ")]
    case .picked:
      return items.filter { $0.state == .now }.map { "決まった案：" + noted(text(labelFirst($0)), $0) }
        + (items.contains { $0.state == .rejected }
          ? ["見送った案：" + items.filter { $0.state == .rejected }.map { noted(text(labelFirst($0)), $0) }.joined(separator: "、")] : [])
    case .stillOpen:
      return items.map { "まだ：" + noted([$0.label, $0.value].compactMap { $0 }.joined(separator: " "), $0) }
    case .split:
      return [text(labelFirst(items[0])) + " → " + items.dropFirst().map { noted(text(labelFirst($0)), $0) + open($0, "まだ決めていない") }.joined(separator: "／")]
    case .stopped:
      return ["やめる：" + noted(text(labelFirst(items[0])), items[0])]
    case .comparison:
      return groups().map { name, rows in
        "\(name)：" + rows.map { "\($0.label ?? "") \($0.value ?? "")" + ($0.state == .now ? "（いちばん良い）" : "") }.joined(separator: "、")
      }
    case .beforeAfter:
      return groups().map { name, rows in
        let before = rows.first { $0.state == .before }.map(text) ?? "", now = rows.first { $0.state == .now }.map(text) ?? ""
        return (name.isEmpty ? "" : "\(name)：") + "\(before) → \(now)"
      }
    case .plannedActual:
      return groups().map { name, rows in "\(name)：" + rows.map(named).joined(separator: "、") }
    case .prosCons, .shares:
      return groups().map { name, rows in "\(name)：" + rows.map { noted(text($0), $0) }.joined(separator: "、") }
    case .forAgainst:
      return groups().map { name, rows in "\(name) \(rows.count)人：" + rows.map { $0.label ?? "" }.joined(separator: "、") }
    case .breakdown:
      return [items.map(named).joined(separator: "、")]
    case .outOf:
      return ["\(text(items[1]))のうち\(text(items[0]))"]
    case .range:
      let item = items[0]
      return [noted("\(figure(item.start ?? 0))〜\(figure(item.end ?? 0))\(item.unit ?? "")", item)]
    case .bigNumber:
      return [noted(named(items[0]), items[0])]
    case .remaining:
      return items.map { noted(named($0), $0) + "（いっぱいで\(figure($0.end ?? 0))\($0.unit ?? "")）" + ($0.state == .alert ? "　少ない" : "") }
    case .ingredients, .wishes, .roles, .flashcards:
      return items.map { noted("\($0.label ?? "")：\($0.value ?? "")", $0) }
    case .timeBars:
      return items.map { noted("\($0.label ?? "") \(figure($0.number ?? 0))分", $0) + "（\(figure($0.start ?? 0))分から）" }
    case .dayFlow:
      return items.map { noted("\($0.label ?? "") \($0.value ?? "")", $0) + ($0.state == .alert ? "　※" : "") }
    case .monthDates:
      return items.map { noted("\(shortDate($0.label ?? "")) \($0.value ?? "")", $0) }
    case .steps, .priority:
      return items.enumerated().map { index, item in
        "\(index + 1). " + noted(text(item), item) + (item.state == .alert && view.kind == .steps ? "　※忘れやすい" : "")
      }
    case .peopleDay:
      return groups().map { name, rows in
        "\(name)：" + rows.map { row in
          "\(row.label ?? "") " + (row.state == .notSeen ? "まだ" : noted(row.value ?? "", row)) + (row.state == .alert ? "（いつもとちがう）" : "")
        }.joined(separator: "、")
      }
    case .checkedSpots:
      return list(.alert, "直す所") + list(.notSeen, "見ていない所") + list(.done, "よし")
    case .documents:
      return list(.open, "まだ") + list(.done, "そろった")
    case .makes:
      return [items.filter { $0.state == .before }.map { text(labelFirst($0)) }.joined(separator: "、") + " → "
        + items.filter { $0.state == .now }.map { text(labelFirst($0)) }.joined(separator: "、")]
    case .causeChain:
      return [items.map { noted(text(labelFirst($0)), $0) + open($0, "たぶん") }.joined(separator: " ← ")]
    case .quote:
      return items.map { "「\($0.value ?? "")」" + ($0.label.map { "（\($0)）" } ?? "") }
    }
  }

  static func plain(_ view: SummaryView) -> String {
    let numbered = view.kind == .steps || view.kind == .priority
    return ([view.title] + lines(view).map { (numbered ? "" : "・") + $0 }).joined(separator: "\n")
  }

  /// Read as one sentence by VoiceOver.
  static func spoken(_ view: SummaryView) -> String {
    ([view.title] + lines(view)).joined(separator: "。").replacingOccurrences(of: " → ", with: "から")
      .replacingOccurrences(of: " ← ", with: "。その理由は、").replacingOccurrences(of: "　", with: "。")
  }

  /// Simple HTML that every mail app shows the same way: no image, no style
  /// sheet, no colour that carries meaning.
  static func html(_ view: SummaryView) -> String {
    let rows = lines(view)
    let list = view.kind == .steps || view.kind == .priority
      ? "<ol>" + rows.map { "<li>\(escaped(String($0.drop(while: { $0 != " " }).dropFirst())))</li>" }.joined() + "</ol>"
      : "<ul>" + rows.map { "<li>\(escaped($0))</li>" }.joined() + "</ul>"
    return "<p><b>\(escaped(view.title))</b></p>\(list)"
  }

  private static func labelFirst(_ item: SummaryView.Item) -> SummaryView.Item {
    var item = item
    if item.value == nil { item.value = item.label }
    return item
  }

  static func escaped(_ text: String) -> String {
    text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
      .replacingOccurrences(of: ">", with: "&gt;").replacingOccurrences(of: "\"", with: "&quot;")
  }

  private static func figure(_ value: Double) -> String {
    value == value.rounded() && abs(value) < 1e15 ? String(Int(value)) : String(value)
  }

  static func shortDate(_ text: String) -> String {
    let parts = text.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return text }
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Asia/Tokyo") ?? .current
    guard let date = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2], hour: 12)) else { return text }
    return "\(parts[1])/\(parts[2])(\(["日", "月", "火", "水", "木", "金", "土"][calendar.component(.weekday, from: date) - 1]))"
  }
}
