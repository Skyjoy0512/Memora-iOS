import Foundation
import UserNotifications

/// Keeps recording safety notices separate from task/agent notifications. Only
/// a local alert is scheduled, and only after permission already exists; a
/// denied permission never blocks recording or saving.
enum RecordingNotificationScheduler {
  static let identifier = "memora.recording.attention"
  static let userInfoKey = "memora.recordingAttention"
  static let openScreenValue = "open"

  @MainActor
  static func requestAuthorizationIfNeeded() async {
    let center = UNUserNotificationCenter.current()
    let settings = await center.notificationSettings()
    guard settings.authorizationStatus == .notDetermined else { return }
    _ = try? await center.requestAuthorization(options: [.alert, .sound])
  }

  @MainActor
  static func post(title: String, body: String) async {
    let center = UNUserNotificationCenter.current()
    let settings = await center.notificationSettings()
    guard settings.authorizationStatus == .authorized ||
            settings.authorizationStatus == .provisional else { return }
    let content = UNMutableNotificationContent()
    content.title = title
    content.body = body
    content.sound = .default
    content.userInfo = [userInfoKey: openScreenValue]
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    try? await center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: nil))
  }

  static func cancel() {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    center.removeDeliveredNotifications(withIdentifiers: [identifier])
  }

  static func isRecordingNotice(_ userInfo: [AnyHashable: Any]) -> Bool {
    userInfo[userInfoKey] as? String == openScreenValue
  }
}

extension MemoraModel {
  /// A tapped recording alert returns to the live capture screen, or to the
  /// saved record when the failure path already finished saving it.
  @MainActor
  func openRecordingFromNotification() {
    selectedTab = .home
    if isRecording || (hasUnsavedRecording && !isAwaitingUnlockToSaveRecording) {
      isCapturePresented = true
    } else if let meetingID = pendingMeetingNavigationID {
      openSavedMeeting(meetingID)
    }
    // No live or unsaved capture: stay on Home instead of opening an empty sheet.
  }
}
