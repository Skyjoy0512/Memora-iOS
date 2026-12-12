import Foundation

/// A folder a new source may belong to, with the reason it was suggested.
/// Nothing is filed automatically: the person taps one.
struct SourceFilingSuggestion: Identifiable, Equatable, Sendable {
  var folderID: UUID
  var folderName: String
  var sharedTerms: [String]
  var score: Int

  var id: UUID { folderID }
  var reason: String { sharedTerms.prefix(3).joined(separator: "・") }
}

/// Suggests where an imported source may belong by comparing its words with the
/// words a folder already holds. It is a lexical hint, never a classification:
/// a weak overlap produces no suggestion, and the source is only moved or
/// linked when the person taps the suggestion.
enum SourceFilingSuggestionBuilder {
  struct Folder: Sendable {
    var id: UUID
    var name: String
    /// Titles and bounded summaries of the folder's records.
    var recordTexts: [String]
    /// Current knowledge subjects and values.
    var knowledgeTexts: [String]
  }

  static let minimumSharedTerms = 3
  static let minimumScore = 5
  static let maximumSourceTerms = 400
  static let maximumFolderTerms = 800

  static func suggestions(sourceTitle: String, sourceText: String,
                          folders: [Folder], limit: Int = 2) -> [SourceFilingSuggestion] {
    let sourceTerms = terms(sourceTitle + "\n" + sourceText, maximum: maximumSourceTerms)
    guard sourceTerms.count >= minimumSharedTerms else { return [] }

    var results: [SourceFilingSuggestion] = []
    for folder in folders {
      let nameTerms = terms(folder.name, maximum: 40)
      var recordTerms: Set<String> = []
      for text in folder.recordTexts.prefix(40) {
        recordTerms.formUnion(terms(text, maximum: 200))
        if recordTerms.count >= maximumFolderTerms { break }
      }
      var knowledgeTerms: Set<String> = []
      for text in folder.knowledgeTexts.prefix(40) {
        knowledgeTerms.formUnion(terms(text, maximum: 200))
        if knowledgeTerms.count >= maximumFolderTerms { break }
      }

      let inName = sourceTerms.intersection(nameTerms)
      let inKnowledge = sourceTerms.intersection(knowledgeTerms)
      let inRecords = sourceTerms.intersection(recordTerms)
      let shared = inName.union(inKnowledge).union(inRecords)
      guard shared.count >= minimumSharedTerms else { continue }
      let score = inName.count * 3 + inKnowledge.count * 2 + inRecords.count
      guard score >= minimumScore else { continue }

      let ranked = shared.sorted { left, right in
        let leftWeight = inName.contains(left) ? 3 : (inKnowledge.contains(left) ? 2 : 1)
        let rightWeight = inName.contains(right) ? 3 : (inKnowledge.contains(right) ? 2 : 1)
        if leftWeight != rightWeight { return leftWeight > rightWeight }
        if left.count != right.count { return left.count > right.count }
        return left < right
      }
      // A gram that only repeats a longer shared word adds nothing to the
      // reason the person reads.
      let distinct = ranked.filter { term in
        !ranked.contains { other in
          other != term && other.count > term.count && other.contains(term)
        }
      }
      results.append(SourceFilingSuggestion(
        folderID: folder.id, folderName: folder.name,
        sharedTerms: Array(distinct.prefix(5)), score: score))
    }
    return results.sorted { left, right in
      left.score == right.score ? left.folderName < right.folderName : left.score > right.score
    }.prefix(max(0, limit)).map { $0 }
  }

  /// Words that identify content, not the act of filing. Japanese particles are
  /// treated as separators so a sentence becomes words rather than one run.
  private static let stopwords: Set<String> = [
    "会議", "資料", "記録", "確認", "共有", "今日", "今回", "次回", "内容",
    "プロジェクト", "ファイル", "ページ", "メモ", "まとめ", "対応", "予定",
    "実施", "検討", "以上", "自分", "相手", "もの", "こと", "ため", "よう",
    "サマリ", "について", "および", "など", "する", "した", "して", "です",
    "ます", "この", "その", "あの", "から", "まで", "より", "ある", "いる",
    "ついて", "において", "による", "として",
    "the", "and", "for", "with", "from", "this", "that", "with", "you"
  ]

  private static let particles: Set<Unicode.Scalar> = [
    "の", "は", "が", "を", "に", "で", "と", "や", "へ", "も"
  ]

  static func terms(_ text: String, maximum: Int) -> Set<String> {
    guard maximum > 0 else { return [] }
    let folded = text
      .folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "ja_JP"))
      .lowercased()
    var result: Set<String> = []
    var current = ""

    func add(_ word: String) {
      let characters = Array(word)
      guard characters.count >= 2 else { return }
      if word.unicodeScalars.allSatisfy(\.isASCII) {
        guard characters.count >= 3, !stopwords.contains(word) else { return }
        result.insert(word)
        return
      }
      if characters.count <= 12 {
        if !stopwords.contains(word) { result.insert(word) }
        // Japanese compounds share a prefix or suffix across inflections; the
        // grams let リリース計画 and リリース計画書 meet without treating the
        // whole sentence as one term.
        if characters.count >= 5 {
          for index in 0...(characters.count - 3) {
            guard result.count < maximum else { return }
            result.insert(String(characters[index..<(index + 3)]))
          }
        }
        return
      }
      // A long run without particles or spaces: use overlapping trigrams.
      guard characters.count >= 3 else { return }
      for index in 0...(characters.count - 3) {
        guard result.count < maximum else { return }
        let gram = String(characters[index..<(index + 3)])
        if !stopwords.contains(gram) { result.insert(gram) }
      }
    }

    for scalar in folded.unicodeScalars {
      let isWord = CharacterSet.letters.contains(scalar)
        || CharacterSet.decimalDigits.contains(scalar)
      if isWord && !particles.contains(scalar) {
        current.unicodeScalars.append(scalar)
      } else {
        add(current)
        current = ""
        if result.count >= maximum { break }
      }
    }
    add(current)
    return result
  }
}
