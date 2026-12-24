import Foundation
import UIKit
import UserNotifications

/// Local completion/failure notices for transcription and summaries. The title
/// is hidden when the app lock is enabled, and the feature can be disabled.
enum TaskCompletionNotifier {
  static let enabledKey = "memora.notifications.completion.enabled"
  static let meetingIDKey = "memora.taskCompletion.meetingID"
  static let actionKey = "memora.taskCompletion.action"

  static var isEnabled: Bool {
    UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
  }

  @MainActor
  static func notify(kind: String, meetingID: UUID, meetingTitle: String, success: Bool) async {
    guard isEnabled else { return }
    let active = UIApplication.shared.applicationState == .active
    if active && success { return }
    let center = UNUserNotificationCenter.current()
    let settings = await center.notificationSettings()
    guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }
    let content = UNMutableNotificationContent()
    let locked = AppLockService.isEnabled
    let hiddenTitle = "この記録"
    switch (kind, success) {
    case ("transcription", true):
      content.title = "文字起こしが完了しました"
      content.body = locked ? "タップして記録を開きます。" : "「\(meetingTitle)」を開いて確認できます。"
    case ("transcription", false):
      content.title = "文字起こしを確認してください"
      content.body = locked ? "タップして記録を確認してください。" : "「\(meetingTitle)」の文字起こしを完了できませんでした。音声は保存されています。"
    case ("summary", true):
      content.title = "要約が完了しました"
      content.body = locked ? "タップして記録を開きます。" : "「\(meetingTitle)」の要約を確認できます。"
    default:
      content.title = "要約を確認してください"
      content.body = locked ? "タップして記録を確認してください。" : "「\(meetingTitle)」の要約を完了できませんでした。文字起こしは保存されています。"
    }
    _ = hiddenTitle
    content.sound = .default
    content.userInfo = [meetingIDKey: meetingID.uuidString, actionKey: kind]
    let identifier = "memora.completion.\(kind).\(meetingID.uuidString)"
    try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
  }
}
