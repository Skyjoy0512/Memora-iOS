import Foundation

/// Turns the model's plain outline into a stored document. The layout of each
/// slide is chosen here, so an answer can never ask for a broken page.
enum TaskDraftParser {
  static func document(from text: String, kind: MemoraDocumentKind, fallbackTitle: String) -> MemoraDocument? {
    let lines = unfenced(text)
    switch kind {
    case .document:
      guard let first = lines.firstIndex(where: { !$0.isEmpty }) else { return nil }
      var title = fallbackTitle
      var body = Array(lines[first...])
      if body[0].hasPrefix("# ") {
        title = String(body.removeFirst().dropFirst(2)).trimmingCharacters(in: .whitespaces)
      }
      let markdown = body.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
      guard markdown.count >= 20 else { return nil }
      return MemoraDocument(title: String((title.isEmpty ? fallbackTitle : title).prefix(80)), kind: .document, markdown: markdown)
    case .slides:
      let slides = DocumentSlide.slides(fromOutline: lines.joined(separator: "\n"))
        .filter { !$0.title.isEmpty }
        .prefix(8)
      guard slides.count >= 3 else { return nil }
      let laidOut = slides.enumerated().map { index, slide in
        layout(slide, isFirst: index == 0, isLast: index == slides.count - 1, index: index)
      }
      return MemoraDocument(title: String(laidOut[0].title.prefix(80)), kind: .slides, slides: laidOut)
    }
  }

  static func layout(_ slide: DocumentSlide, isFirst: Bool, isLast: Bool, index: Int = 1) -> DocumentSlide {
    var result = DocumentSlide(id: slide.id, title: String(slide.title.prefix(80)), bullets: [], notes: String(slide.notes.prefix(1_000)))
    let items = slide.bullets.prefix(6).map(item)
    let content: SlideContent
    if isFirst {
      content = SlideContent(layout: .b01, subtitle: slide.bullets.first.map(plain))
    } else if items.isEmpty {
      content = SlideContent(layout: .b04)
    } else if isLast, items.count <= 3 {
      content = SlideContent(layout: .m35, items: items)
    } else if (2...4).contains(items.count), items.allSatisfy({ isStep($0.heading) }) {
      content = SlideContent(layout: .b05, items: items)
    } else if items.count <= 4 {
      // Neighbouring pages look different: cards, then a numbered list.
      content = SlideContent(layout: index.isMultiple(of: 2) ? .m01 : items.count == 3 ? .m19 : .b08, items: items)
    } else {
      content = SlideContent(layout: .m01, items: items)
    }
    result.composition = content
    guard PresentationValidator.issues(for: result).contains(where: \.isError) else { return result }
    // Words that do not fit the drawing keep the plain list, which can wrap.
    result.composition = nil
    result.bullets = slide.bullets.prefix(6).map { String(plain($0).prefix(80)) }
    return result
  }

  private static func item(_ bullet: String) -> SlideContent.Item {
    let text = plain(bullet)
    if let mark = text.firstIndex(where: { $0 == "：" || $0 == ":" }), mark != text.startIndex {
      let heading = String(text[..<mark]).trimmingCharacters(in: .whitespaces)
      let body = String(text[text.index(after: mark)...]).trimmingCharacters(in: .whitespaces)
      // A clock time or an open point is not a heading.
      if heading.count <= 20, !body.isEmpty, !heading.hasPrefix("（"), !(heading.last?.isNumber == true && body.first?.isNumber == true) {
        return SlideContent.Item(heading: heading, body: body)
      }
    }
    return SlideContent.Item(heading: text, body: "")
  }

  /// A heading that names a moment belongs in an order.
  private static func isStep(_ heading: String) -> Bool {
    let marks = ["月", "週", "日", "まず", "次に", "最後", "その後", "年", "期"]
    return marks.contains { heading.contains($0) } || heading.first?.isNumber == true
  }

  private static func plain(_ text: String) -> String {
    text.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "`", with: "")
      .trimmingCharacters(in: .whitespaces)
  }

  private static func unfenced(_ text: String) -> [String] {
    text.components(separatedBy: .newlines)
      .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "\r")) }
      .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("```") }
  }
}
