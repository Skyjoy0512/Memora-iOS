import Foundation

/// Words that are put right after recognition. Apple's long-form recogniser
/// takes no word list, so names registered in the glossary would otherwise
/// never reach the transcript.
enum TranscriptCorrections {
  struct Pair: Codable, Hashable, Identifiable, Sendable {
    var heard: String
    var correct: String
    var id: String { heard }
  }

  static let storageKey = "memora.transcription.corrections"
  static let limit = 200

  static func stored(_ defaults: UserDefaults = .standard) -> [Pair] {
    guard let data = defaults.data(forKey: storageKey) else { return [] }
    return (try? JSONDecoder().decode([Pair].self, from: data)) ?? []
  }

  static func remember(_ pair: Pair, in defaults: UserDefaults = .standard) {
    var pairs = stored(defaults).filter { $0.heard != pair.heard }
    pairs.append(pair)
    if let data = try? JSONEncoder().encode(Array(pairs.suffix(limit))) { defaults.set(data, forKey: storageKey) }
  }

  static func forget(heard: String, in defaults: UserDefaults = .standard) {
    let pairs = stored(defaults).filter { $0.heard != heard }
    if let data = try? JSONEncoder().encode(pairs) { defaults.set(data, forKey: storageKey) }
  }

  /// First the words the person corrected before, then glossary words written
  /// another way (「メモラ」 for 「Memora」). A word written in kanji is left
  /// alone: many different words are read the same.
  static func apply(_ text: String, pairs: [Pair], glossary: [String]) -> String {
    var result = text
    for pair in pairs.sorted(by: { $0.heard.count > $1.heard.count }) {
      result = replacing(pair.heard, with: pair.correct, in: result)
    }
    let spellings = Dictionary(glossary.compactMap { term -> (String, String)? in
      let key = sound(term)
      return key.count >= 3 ? (key, term) : nil
    }, uniquingKeysWith: { first, _ in first })
    guard !spellings.isEmpty else { return result }
    var output = "", run = "", runKind = Kind.other
    func flush() {
      output += runKind == .katakana || runKind == .latin ? (spellings[sound(run)] ?? run) : run
      run = ""
    }
    for character in result {
      let kind = kind(character)
      if kind != runKind { flush(); runKind = kind }
      run.append(character)
    }
    flush()
    return output
  }

  /// Replaces whole words only: 「目盛り」 is not found inside 「目盛り板」
  /// when both sides of the edge are the same kind of letter.
  static func replacing(_ heard: String, with correct: String, in text: String) -> String {
    var output = "", rest = Substring(text)
    while let range = nextWord(heard, in: rest, before: output.last) {
      output += rest[..<range.lowerBound] + correct
      rest = rest[range.upperBound...]
    }
    return output + rest
  }

  static func contains(_ heard: String, in text: String) -> Bool {
    nextWord(heard, in: Substring(text), before: nil) != nil
  }

  enum Kind { case kanji, hiragana, katakana, latin, other }

  static func kind(_ character: Character) -> Kind {
    guard let scalar = character.unicodeScalars.first?.value else { return .other }
    switch scalar {
    case 0x3041...0x309F: return .hiragana
    case 0x30A1...0x30FF, 0xFF66...0xFF9F, 0x31F0...0x31FF: return .katakana
    case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x3005: return .kanji
    default: return character.isLetter || character.isNumber ? .latin : .other
    }
  }

  private static func nextWord(_ word: String, in text: Substring, before: Character?) -> Range<Substring.Index>? {
    guard let first = word.first, let last = word.last else { return nil }
    var from = text.startIndex
    while from < text.endIndex, let range = text.range(of: word, range: from..<text.endIndex) {
      let previous = range.lowerBound > text.startIndex ? text[text.index(before: range.lowerBound)] : before
      let next = range.upperBound < text.endIndex ? text[range.upperBound] : nil
      if !joins(previous, first), !joins(last, next) { return range }
      from = text.index(after: range.lowerBound)
    }
    return nil
  }

  private static func joins(_ left: Character?, _ right: Character?) -> Bool {
    guard let left, let right else { return false }
    let a = kind(left)
    return a == kind(right) && a != .other && a != .hiragana
  }

  /// How a word sounds, close enough to match 「メモラ」, 「めもら」 and "Memora".
  private static func sound(_ word: String) -> String {
    let plain = word.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
    let kana = plain.applyingTransform(.latinToKatakana, reverse: false) ?? plain
    return (kana.applyingTransform(.hiraganaToKatakana, reverse: false) ?? kana)
      .filter { $0 != "ー" && $0 != "・" && !$0.isWhitespace }
  }
}
