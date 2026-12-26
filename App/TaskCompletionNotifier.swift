import Foundation
import UIKit
import UserNotifications

/// Local completion/failure notices for transcription and summaries. The title
/// is hidden when the app lock is enabled, and the feature can be disabled.
enum TaskCompletionNotifier {
  static let enabledKey = "memora.notifications.completion.enabled"
  static let meetingIDKey = "memora.taskCompletion.meetingID"
  static let researchIDKey = "memora.taskCompletion.researchID"
  static let actionKey = "memora.taskCompletion.action"

  static var isEnabled: Bool {
    UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
  }

  @MainActor
  static func notify(kind: String, meetingID: UUID, meetingTitle: String, success: Bool) async {
    guard isEnabled else { return }
    let active = UIApplication.shared.applicationState == .active
    if kind == "research" {
      guard !active else { return }
    } else if active && success { return }
    let center = UNUserNotificationCenter.current()
    let settings = await center.notificationSettings()
    guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
    let content = UNMutableNotificationContent()
    let locked = AppLockService.isEnabled
    let hiddenTitle = "この記録"
    switch (kind, success) {
    case ("transcription", true):
      content.title = "文字起こしができました"
      content.body = locked ? "タップして開けます" : "「\(meetingTitle)」を読めます"
    case ("transcription", false):
      content.title = "文字起こしができませんでした"
      content.body = locked ? "タップして確認できます" : "「\(meetingTitle)」の音声は残っています。もう一度試せます。"
    case ("summary", true):
      content.title = "要約ができました"
      content.body = locked ? "タップして開けます" : "「\(meetingTitle)」の要約を読めます"
    case ("research", true):
      content.title = "調べ終わりました"
      content.body = locked ? "タップして開けます" : "「\(meetingTitle)」を読めます"
    default:
      content.title = "要約ができませんでした"
      content.body = locked ? "タップして確認できます" : "「\(meetingTitle)」の文字起こしは残っています。もう一度試せます。"
    }
    _ = hiddenTitle
    content.sound = .default
    content.userInfo = [meetingIDKey: meetingID.uuidString,
                        researchIDKey: meetingID.uuidString, actionKey: kind]
    let identifier = "memora.completion.\(kind).\(meetingID.uuidString)"
    try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
  }
}
