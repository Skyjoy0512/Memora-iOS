import Foundation

struct FolderChatSuggestion: Identifiable, Equatable, Sendable {
  var id: String
  var text: String
}

/// Deterministic prompt candidates from what a folder actually contains. It
/// never calls a model and never asks about meetings, documents or sources the
/// folder does not have.
enum FolderChatSuggestions {
  static func make(
    meetingCount: Int,
    sourceCount: Int,
    documentCount: Int,
    openTaskCount: Int,
    decisionCount: Int,
    openQuestionCount: Int
  ) -> [FolderChatSuggestion] {
    guard meetingCount + sourceCount + documentCount > 0 || openTaskCount > 0 else { return [] }
    var result: [FolderChatSuggestion] = []
    var seen: Set<String> = []

    func add(_ text: String) {
      guard result.count < 3, seen.insert(text).inserted else { return }
      result.append(FolderChatSuggestion(id: "suggestion-\(result.count)", text: text))
    }

    if openQuestionCount > 0 {
      add("未解決の課題を整理して")
    }
    if meetingCount > 0 {
      if decisionCount > 0 {
        add("直近の会議で決まったことを教えて")
      }
      if meetingCount >= 2 {
        add("前回の会議から変わった点は？")
      }
      if openQuestionCount == 0 {
        add("次回の会議で確認すべきことは？")
      }
      add("このフォルダの経緯をまとめて")
    }
    if openTaskCount > 0 {
      add("未対応のタスクを整理して")
    }
    if documentCount > 0 {
      add(documentCount >= 2 ? "資料の内容を比較して" : "資料の要点をまとめて")
    }
    if sourceCount > 0 {
      add("参考資料の要点をまとめて")
      if sourceCount >= 2 { add("参考資料の内容を比較して") }
    }
    return result
  }
}
