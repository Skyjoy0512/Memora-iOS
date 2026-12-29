import Foundation

/// Decides, from the words of a next step alone, whether a draft would help
/// and in which form. No model is asked: the same words always give the same
/// answer, and a step that needs no document gets none.
enum TaskDraftPlanner {
  /// More than two drafts after one meeting would be noise.
  static let maximumPerMeeting = 2

  private static let never = ["撮", "電話", "予約", "買", "購入", "支払", "振込", "振り込", "に参加", "に出席", "を訪問",
                              "掃除", "返却", "受け取", "申し込", "インストール", "読む", "読んで", "確認する", "確認して"]
  private static let slideNouns = ["スライド", "プレゼン", "パワポ", "powerpoint", "登壇", "発表"]
  private static let paperNouns = ["案内文", "文面", "文章", "本文", "原稿", "下書き", "台本", "報告書", "報告文", "提案書",
                                   "企画書", "計画書", "手順書", "マニュアル", "仕様書", "要件", "議題", "アジェンダ", "返信",
                                   "メール", "お知らせ", "募集", "一覧", "リスト", "まとめ", "質問", "案", "計画", "手順"]
  private static let writings = ["案内文", "文面", "文章", "原稿", "台本", "報告書", "提案書", "企画書", "計画書", "手順書",
                                 "マニュアル", "仕様書", "メール"]
  private static let makeVerbs = ["作", "書", "まとめ", "用意", "準備", "考え", "起こ", "整理", "練", "仕上げ"]
  private static let tellVerbs = ["送", "伝え", "知らせ", "返信", "出す", "提出", "共有", "依頼", "案内"]
  private static let showVerbs = ["見せ", "提案", "説明", "報告", "発表", "相談して決め", "承認", "許可"]
  private static let audiences = ["部長", "課長", "役員", "社長", "上司", "経営", "取締役", "お客", "顧客", "先方", "クライアント",
                                  "投資家", "委員会", "全社", "会議で"]
  private static let messageNouns = ["案内文", "文面", "メール", "返信", "お知らせ", "募集", "報告"]

  static func kind(title: String, detail: String = "") -> MemoraDocumentKind? {
    let title = title.lowercased()
    func has(_ words: [String], in text: String) -> Bool { words.contains { text.contains($0) } }
    guard !title.isEmpty, !has(never, in: title) else { return nil }
    let makes = has(makeVerbs, in: title)
    let shows = has(showVerbs, in: title)
    if has(slideNouns, in: title) { return makes || shows || has(tellVerbs, in: title) ? .slides : nil }
    // A named kind of writing stays writing, whoever reads it.
    if has(writings, in: title), makes || shows || has(tellVerbs, in: title) { return .document }
    // Showing something to a person who decides needs pages to show.
    if shows, has(audiences, in: title) { return .slides }
    if title.contains("資料") { return makes || shows ? .slides : nil }
    if has(messageNouns, in: title), has(tellVerbs, in: title) || makes || shows { return .document }
    if has(paperNouns, in: title), makes { return .document }
    // A message to people is written before it is sent.
    if has(["案内"], in: title), has(["送", "出"], in: title) { return .document }
    return nil
  }

  struct Candidate: Equatable {
    var id: UUID
    var title: String
    var detail: String
    var dueDate: Date?
  }

  /// The nearest deadlines first; a step without one comes after.
  static func choose(_ candidates: [Candidate], existing: Int) -> [Candidate] {
    let room = max(0, maximumPerMeeting - existing)
    return Array(candidates
      .enumerated()
      .filter { kind(title: $0.element.title, detail: $0.element.detail) != nil }
      .sorted { lhs, rhs in
        let left = lhs.element.dueDate ?? .distantFuture, right = rhs.element.dueDate ?? .distantFuture
        return left == right ? lhs.offset < rhs.offset : left < right
      }
      .map(\.element)
      .prefix(room))
  }
}
