import Foundation
import UserNotifications

/// Local notifications for the times the app may be in the background: an
/// interruption, a low-battery save, and the two-hour reminder while the wrist
/// is down. The two-hour reminder is soundless.
final class WatchNotificationScheduler: NSObject, UNUserNotificationCenterDelegate {
  static let shared = WatchNotificationScheduler()

  private let center = UNUserNotificationCenter.current()
  private let twoHourID = "memora.watch.twoHour"
  private let interruptionID = "memora.watch.interruption"
  private let batteryID = "memora.watch.battery"

  /// Returns true while the wrist is down, so the soundless two-hour reminder
  /// is shown instead of being suppressed as a foreground duplicate.
  var shouldPresentInForeground: (() -> Bool)?

  func configure() {
    center.delegate = self
  }

  /// Ask for notification permission when the person first starts a recording,
  /// not when the app merely opens.
  func ensureAuthorization() async {
    let settings = await center.notificationSettings()
    guard settings.authorizationStatus == .notDetermined else { return }
    _ = try? await center.requestAuthorization(options: [.alert, .sound])
  }

  func scheduleTwoHourReminder(after seconds: TimeInterval) {
    center.removePendingNotificationRequests(withIdentifiers: [twoHourID])
    guard seconds > 0.5 else { return }
    let content = UNMutableNotificationContent()
    content.title = "まだ録音中です"
    content.body = "録音は続いています。"
    content.sound = nil
    let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
    center.add(UNNotificationRequest(identifier: twoHourID, content: content, trigger: trigger))
  }

  func cancelTwoHourReminder() {
    center.removePendingNotificationRequests(withIdentifiers: [twoHourID])
  }

  func notifyInterruption() {
    let content = UNMutableNotificationContent()
    content.title = "録音が止まりました"
    content.body = "録音を続けるには、Memoraを開いてください。"
    content.sound = .default
    center.add(UNNotificationRequest(identifier: interruptionID, content: content, trigger: nil))
  }

  func notifyBatteryStopped() {
    let content = UNMutableNotificationContent()
    content.title = "録音を保存しました"
    content.body = "電池が残り少ないため、録音を止めました。"
    content.sound = .default
    center.add(UNNotificationRequest(identifier: batteryID, content: content, trigger: nil))
  }

  func userNotificationCenter(_ center: UNUserNotificationCenter,
                              willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
    if shouldPresentInForeground?() == true {
      return [.banner]
    }
    return []
  }
}
