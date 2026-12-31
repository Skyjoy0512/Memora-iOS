import CoreText
import Foundation

enum PresentationText {
  static func widestLine(_ element: PresentationElement) -> Double {
    return lines(element).map { text in
      CTLineGetTypographicBounds(CTLineCreateWithAttributedString(attributed(text, element: element)), nil, nil, nil)
    }.max() ?? 0
  }

  static func font(size: Double, bold: Bool, name: String = PresentationTheme.font) -> CTFont {
    let font = CTFontCreateWithName(name as CFString, size, nil)
    return bold ? CTFontCreateCopyWithSymbolicTraits(font, size, nil, .traitBold, .traitBold) ?? font : font
  }

  static func attributed(_ text: String, element: PresentationElement) -> NSAttributedString {
    let key = NSAttributedString.Key(kCTFontAttributeName as String)
    let result = NSMutableAttributedString(string: text, attributes: [key: font(size: element.fontSize, bold: element.bold, name: element.fontName)])
    if let latin = element.latinFontName, latin != element.fontName {
      let face = font(size: element.fontSize, bold: element.bold, name: latin)
      var offset = 0
      for character in text {
        let count = String(character).utf16.count
        if character.unicodeScalars.allSatisfy({ $0.value < 128 }) { result.addAttribute(key, value: face, range: NSRange(location: offset, length: count)) }
        offset += count
      }
    }
    return result
  }

  /// Keeps one or two characters from standing alone on the last line, and
  /// prefers to break after a comma or a particle when one is close.
  static func balanced(_ lines: [String]) -> [String] {
    guard lines.count >= 2, let last = lines.last, last.count <= 4 else { return lines }
    var result = lines
    let previous = Array(lines[lines.count - 2])
    guard previous.count >= 10 else { return lines }
    let joins: Set<Character> = ["、", "。", "に", "を", "は", "が", "で", "と", "の", "へ", "も", "・"]
    let latest = previous.count - max(1, 4 - last.count), earliest = max(previous.count / 2, latest - 8)
    guard earliest <= latest else { return lines }
    let isWord: (Character) -> Bool = { $0.isASCII && ($0.isLetter || $0.isNumber) }
    let clean = (earliest...latest).reversed().filter {
      !(isWord(previous[$0 - 1]) && isWord(previous[$0])) && previous.count - $0 + last.count <= $0
    }
    guard let cut = clean.first(where: { joins.contains(previous[$0 - 1]) && !joins.contains(previous[$0]) }) ?? clean.first
    else { return lines }
    result[lines.count - 2] = String(previous[..<cut])
    result[lines.count - 1] = String(previous[cut...]) + last
    return result
  }

  static func lines(_ element: PresentationElement) -> [String] {
    return element.text.components(separatedBy: .newlines).flatMap { paragraph -> [String] in
      guard !paragraph.isEmpty else { return [""] }
      let source = paragraph as NSString
      let typesetter = CTTypesetterCreateWithAttributedString(attributed(paragraph, element: element))
      var result: [String] = [], offset = 0
      while offset < source.length {
        let count = max(1, CTTypesetterSuggestLineBreak(typesetter, offset, max(1, element.width * 0.94)))
        let range = source.rangeOfComposedCharacterSequences(for: NSRange(location: offset, length: min(count, source.length - offset)))
        result.append(source.substring(with: range)); offset = NSMaxRange(range)
      }
      return balanced(result)
    }
  }
}
