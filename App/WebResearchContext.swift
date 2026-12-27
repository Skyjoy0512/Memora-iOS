import Foundation

enum WebResearchContext {
  static let citationScheme = "memora-web-cite"
  struct Value: Sendable { var text: String; var sent: [WebResearchSource] }
  static func build(_ sources: [WebResearchSource], budget: Int) -> Value {
    var text = "", sent: [WebResearchSource] = []
    for source in sources {
      let header = "【Web\(sent.count + 1)】\(source.title.prefix(100))（\(source.kind.label)）\n"
      let remaining = budget - text.count - header.count - 2
      guard remaining >= 50 else { break }
      var clipped = source
      clipped.text = String(source.text.prefix(min(2_000, remaining)))
      guard !clipped.text.isEmpty else { continue }
      text += header + clipped.text + "\n\n"
      sent.append(clipped)
    }
    return Value(text: text, sent: sent)
  }
  static func cited(_ answer: String, sent: [WebResearchSource]) -> [UUID] {
    guard let regex = try? NSRegularExpression(pattern: "【Web([0-9]+)】") else { return [] }
    var indices = Set<Int>()
    for match in regex.matches(in: answer, range: NSRange(answer.startIndex..., in: answer)) {
      if let range = Range(match.range(at: 1), in: answer), let value = Int(answer[range]), sent.indices.contains(value - 1) {
        indices.insert(value - 1)
      }
    }
    return indices.sorted().map { sent[$0].id }
  }

  static func linked(_ answer: String, sent: [WebResearchSource]) -> AttributedString {
    guard let regex = try? NSRegularExpression(pattern: "【Web([0-9]+)】") else { return AttributedString(answer) }
    var result = AttributedString()
    var cursor = answer.startIndex
    for match in regex.matches(in: answer, range: NSRange(answer.startIndex..., in: answer)) {
      guard let range = Range(match.range, in: answer), let numberRange = Range(match.range(at: 1), in: answer) else { continue }
      result.append(AttributedString(String(answer[cursor..<range.lowerBound])))
      if let number = Int(answer[numberRange]), sent.indices.contains(number - 1) {
        var marker = AttributedString(String(answer[range]))
        marker.link = sent[number - 1].url
        result.append(marker)
      }
      cursor = range.upperBound
    }
    result.append(AttributedString(String(answer[cursor...])))
    return result
  }

  static func markdownLinked(_ answer: String, sent: [WebResearchSource]) -> String {
    guard let regex = try? NSRegularExpression(pattern: "【Web([0-9]+)】") else { return answer }
    let text = answer as NSString
    let matches = regex.matches(in: answer, range: NSRange(location: 0, length: text.length))
    var result = ""
    var cursor = 0
    var previousWasCitation = false
    for match in matches {
      defer { cursor = NSMaxRange(match.range) }
      if match.range.location > cursor {
        let plain = text.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
        result += plain
        if !plain.isEmpty { previousWasCitation = false }
      }
      guard let numberRange = Range(match.range(at: 1), in: answer),
            let number = Int(answer[numberRange]), sent.indices.contains(number - 1) else { continue }
      if previousWasCitation { result += "・" }
      result += "[\(number)](\(citationScheme)://\(number))"
      previousWasCitation = true
    }
    if cursor < text.length { result += text.substring(from: cursor) }
    return result
  }

  static func source(for url: URL, sent: [WebResearchSource]) -> WebResearchSource? {
    guard url.scheme == citationScheme, let number = Int(url.host ?? ""), sent.indices.contains(number - 1) else { return nil }
    return sent[number - 1]
  }
}
