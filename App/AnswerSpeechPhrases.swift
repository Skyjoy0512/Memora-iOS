import Foundation

/// Cuts an answer where a reader would breathe. Joined together the phrases are
/// the spoken text, so a position the voice reports finds its phrase.
enum AnswerSpeechPhrases {
  static func make(from text: String) -> [String] {
    var result: [String] = []
    var current = ""
    func flush() {
      guard !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        // Blank lines stay with the phrase before them.
        if !current.isEmpty, !result.isEmpty { result[result.count - 1] += current }
        current = ""
        return
      }
      result.append(current)
      current = ""
    }
    for character in text {
      current.append(character)
      if "。！？!?\n".contains(character) || (character == "、" && current.count >= 12) { flush() }
    }
    flush()
    return result
  }

  /// The phrases of each paragraph, as ranges.
  static func paragraphs(_ phrases: [String]) -> [Range<Int>] {
    var result: [Range<Int>] = []
    var start = 0
    for index in phrases.indices where phrases[index].contains("\n") || index == phrases.count - 1 {
      result.append(start..<index + 1)
      start = index + 1
    }
    return result
  }
}
