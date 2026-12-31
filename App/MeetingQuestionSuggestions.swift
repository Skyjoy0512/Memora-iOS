import Foundation

enum MeetingQuestionSuggestions {
  static func make(summary: String, infographic: MeetingInfographic?) -> [String] {
    if let infographic { return infographic.content.questions }
    let extracted = MarkdownSummaryExtractor.extract(from: summary)
    var result: [String] = []
    if let decision = extracted.decisions.first {
      result.append("「\(excerpt(decision))」に決めたのはなぜ？")
    } else { result.append("いちばん大事なことは？") }
    if let question = extracted.openQuestions.first {
      result.append("「\(excerpt(question))」を決めるには、何が分かればいい？")
    } else { result.append("まだ決まっていないことは？") }
    if let action = extracted.actions.first {
      result.append("「\(excerpt(action.title))」は、何から始めればいい？")
    } else { result.append("次に何をすればいい？") }
    return result
  }

  private static func excerpt(_ text: String) -> String {
    let plain = text.replacingOccurrences(of: "**", with: "").split(separator: "／").first.map(String.init) ?? text
    return String(plain.prefix(36)) + (plain.count > 36 ? "…" : "")
  }
}
