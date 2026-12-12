import Foundation

/// A folder suggestion is a lexical hint with a reason. It must pick the folder
/// that shares content words, stay silent when the overlap is generic, and never
/// treat the source's current folder as a destination.
@main
struct SourceFilingSuggestionChecks {
  static func main() {
    let productID = UUID()
    let financeID = UUID()
    let otherProductID = UUID()
    let product = SourceFilingSuggestionBuilder.Folder(
      id: productID, name: "商品企画",
      recordTexts: ["リリース計画 認証基盤の見直し", "リリース日は1月10日"],
      knowledgeTexts: ["リリース日\nリリース日は1月10日", "認証方式\n認証方式はOAuth"])
    let finance = SourceFilingSuggestionBuilder.Folder(
      id: financeID, name: "経理",
      recordTexts: ["予算と見積の確認", "経費精算の締め切り"],
      knowledgeTexts: ["予算\n予算は500万円"])
    let other = SourceFilingSuggestionBuilder.Folder(
      id: otherProductID, name: "製品",
      recordTexts: ["リリース計画と認証基盤の話"], knowledgeTexts: [])

    let title = "リリース計画書"
    let text = "リリース日と認証基盤の見直しについて。認証方式はOAuthを検討。"
    let suggestions = SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: title, sourceText: text,
      folders: [product, finance, other])
    precondition(suggestions.count == 2, "expected the two related folders")
    precondition(suggestions[0].folderID == productID, "the stronger folder was not first")
    precondition(!suggestions.contains { $0.folderID == financeID },
                 "an unrelated folder was suggested")
    precondition(!suggestions[0].reason.isEmpty)
    precondition(suggestions[0].reason.contains("認証基盤") || suggestions[0].reason.contains("認証方式"),
                 "the reason did not name a shared content word")

    // A folder the source already belongs to is excluded by the caller.
    let withoutCurrent = SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: title, sourceText: text, folders: [finance, other])
    precondition(withoutCurrent.count == 1 && withoutCurrent[0].folderID == otherProductID)

    // Too little text is not a hint.
    precondition(SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: "資料", sourceText: "メモ", folders: [product, finance]).isEmpty)

    // Generic meeting words alone are not a hint.
    let generic = SourceFilingSuggestionBuilder.Folder(
      id: UUID(), name: "会議", recordTexts: ["会議の資料を確認"], knowledgeTexts: [])
    precondition(SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: "会議", sourceText: "資料を確認する", folders: [generic]).isEmpty)

    // No folders, no suggestion.
    precondition(SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: title, sourceText: text, folders: []).isEmpty)

    // The limit is honoured.
    let many = (0..<5).map { index in
      SourceFilingSuggestionBuilder.Folder(
        id: UUID(), name: "企画\(index)",
        recordTexts: ["リリース計画 認証基盤 見直し 認証方式"],
        knowledgeTexts: ["リリース日\nリリース日は1月10日"])
    }
    precondition(SourceFilingSuggestionBuilder.suggestions(
      sourceTitle: title, sourceText: text, folders: many, limit: 1).count == 1)
    print("SourceFilingSuggestionChecks: passed (content overlap only, current folder excluded by the caller, generic words and short text refused, reason named, limit honoured)")
  }
}
