import Foundation

/// Markdown is how a summary is stored. Outside Memora its marks are noise.
enum MarkdownPlainText {
  static func make(_ markdown: String) -> String {
    var result: [String] = [], header: [String] = []
    for raw in markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
      let indent = raw.prefix { $0 == " " || $0 == "\t" }.reduce(0) { $0 + ($1 == "\t" ? 2 : 1) }
      let line = raw.trimmingCharacters(in: .whitespaces)
      if line.hasPrefix("|"), line.hasSuffix("|"), line.count > 1 {
        let cells = line.dropFirst().dropLast().components(separatedBy: "|").map { inline($0.trimmingCharacters(in: .whitespaces)) }
        if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { "-: ".contains($0) } }) { continue }
        if header.isEmpty { header = cells; continue }
        let rest = zip(header.dropFirst(), cells.dropFirst()).filter { !$0.1.isEmpty }.map { $0.0.isEmpty ? $0.1 : "\($0.0) \($0.1)" }
        result.append("・" + (cells.first ?? "") + (rest.isEmpty ? "" : "：" + rest.joined(separator: "、")))
        continue
      }
      header = []
      if ["---", "***", "___"].contains(line) || line.hasPrefix("```") { continue }
      if line.hasPrefix("#") {
        let text = inline(String(line.drop { $0 == "#" }).trimmingCharacters(in: .whitespaces))
        if !text.isEmpty { result.append("■ " + text) }
        continue
      }
      if let task = ["- [ ] ", "* [ ] "].first(where: line.hasPrefix) { result.append("□ " + inline(String(line.dropFirst(task.count)))); continue }
      if let task = ["- [x] ", "- [X] ", "* [x] "].first(where: line.hasPrefix) { result.append("済 " + inline(String(line.dropFirst(task.count)))); continue }
      if let bullet = ["- ", "* ", "+ "].first(where: line.hasPrefix) {
        let text = inline(String(line.dropFirst(bullet.count)))
        result.append(indent >= 2 ? String(repeating: "　", count: min(3, indent / 2)) + "→ " + text : "・" + text)
        continue
      }
      if line.hasPrefix(">") { result.append(inline(String(line.dropFirst()).trimmingCharacters(in: .whitespaces))); continue }
      result.append(inline(line))
    }
    var tidy: [String] = []
    for line in result where !(line.isEmpty && (tidy.last?.isEmpty ?? true)) { tidy.append(line) }
    while tidy.last?.isEmpty == true { tidy.removeLast() }
    return tidy.joined(separator: "\n")
  }

  static func inline(_ text: String) -> String {
    var text = text
    for mark in ["**", "__", "~~", "`"] { text = text.replacingOccurrences(of: mark, with: "") }
    // [見積もり](https://…) reads as 見積もり（https://…）
    while let open = text.range(of: "["), let middle = text.range(of: "](", range: open.upperBound..<text.endIndex),
          let close = text.range(of: ")", range: middle.upperBound..<text.endIndex) {
      let name = text[open.upperBound..<middle.lowerBound], link = text[middle.upperBound..<close.lowerBound]
      text.replaceSubrange(open.lowerBound..<close.upperBound, with: link.hasPrefix("http") ? "\(name)（\(link)）" : String(name))
    }
    return text
  }
}
