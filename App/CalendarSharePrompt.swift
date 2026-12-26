import Foundation

/// One wording for asking before calendar events are shared with a cloud AI,
/// used by the read_calendar tool and journal questions alike.
enum CalendarSharePrompt {
  static let title = "予定を選択中のAIへ共有"
  static let confirmTitle = "共有する"
  static let contentLine = "共有する内容: 予定名・開始/終了日時・終日設定（最大30件）。"

  static func approval(messageID: UUID, targetLine: String) -> AgentApproval {
    AgentApproval(messageID: messageID, icon: .calendar, title: title,
                  lines: [targetLine, contentLine], confirmTitle: confirmTitle)
  }
}
