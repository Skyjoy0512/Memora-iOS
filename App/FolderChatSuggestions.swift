import Foundation

struct FolderChatSuggestion: Identifiable, Equatable, Sendable {
  var id: String
  var text: String
}

/// Deduplicated counts from one folder's actual AI evidence scope.
struct FolderChatScopeCounts: Equatable, Sendable {
  var meetingCount = 0
  var sourceCount = 0
  var documentCount = 0
  var openTaskCount = 0
  var overdueTaskCount = 0
  var decisionCount = 0
  var openQuestionCount = 0
}

struct FolderChatScopeCacheKey: Hashable {
  var folderID: UUID
  var workspaceID: String?
  var generation: UUID
  var cloud: Bool
  var knowledgeRevision: Int
  /// Overdue counts depend on the calendar day and zone; a cache hit from
  /// yesterday (or another zone) must not keep a stale overdue suggestion.
  var startOfDay: Date
  var timeZoneID: String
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
    overdueTaskCount: Int = 0,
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
      add("決まっていない課題を整理して")
    }
    if overdueTaskCount > 0 {
      add("期限を過ぎているタスクを確認して")
    }
    if meetingCount >= 2 {
      add("前回の会議から変わった点は？")
    }
    if decisionCount > 0 {
      add("直近の決定事項をまとめて")
    }
    if sourceCount >= 2 {
      add("資料の違いを比較して")
    } else if sourceCount == 1 {
      add("この資料の要点をまとめて")
    }
    if openTaskCount > 0 {
      add("未対応のタスクを整理して")
    }
    if meetingCount > 0 {
      add("このフォルダの経緯をまとめて")
    }
    if documentCount >= 2 {
      add("成果物の内容を比較して")
    } else if documentCount == 1 {
      add("成果物の要点をまとめて")
    }
    return result
  }
}
