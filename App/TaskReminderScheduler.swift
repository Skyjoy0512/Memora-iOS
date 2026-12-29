import Foundation
import UserNotifications

/// Schedules one local notification for a task's due date, at 9:00. Nothing is
/// scheduled unless the task asks for a reminder, and the identifier is the
/// task's id so it can be replaced or removed without guessing.
extension Notification.Name {
  /// Posted when a task reminder is tapped, carrying the task's id.
  static let taskReminderTapped = Notification.Name("memoraTaskReminderTapped")
}

enum TaskReminderScheduler {
  static let taskIDKey = "taskID"

  /// The notification's identifier for a task.
  static func identifier(for taskID: UUID) -> String {
    "memora.task.\(taskID.uuidString)"
  }

  static func taskID(in userInfo: [AnyHashable: Any]) -> UUID? {
    guard let value = userInfo[taskIDKey] as? String else { return nil }
    return UUID(uuidString: value)
  }

  /// Asks for permission, only when a reminder is first turned on.
  static func requestAuthorization() async -> Bool {
    let center = UNUserNotificationCenter.current()
    do {
      return try await center.requestAuthorization(options: [.alert, .sound, .badge])
    } catch {
      return false
    }
  }

  /// Registers or clears the reminder for a task to match its state now.
  static func refresh(_ task: MemoraTask) {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [identifier(for: task.id)])

    guard task.remindsAtDue, !task.isCompleted, let dueDate = task.dueDate else { return }
    guard let components = fireComponents(dueDate: dueDate, reminderTime: task.reminderTime),
          let fireDate = Calendar.current.date(from: components),
          fireDate > .now else { return }

    let content = UNMutableNotificationContent()
    // With the app locked, the Lock Screen must not show what the task says.
    content.title = UserDefaults.standard.bool(forKey: "memora.appLock") ? "タスク" : task.title
    content.body = "今日が期限です"
    content.sound = .default
    content.userInfo = [taskIDKey: task.id.uuidString]

    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
    center.add(UNNotificationRequest(identifier: identifier(for: task.id), content: content, trigger: trigger))
  }

  /// The due day with the chosen time (9:00 when none is set).
  static func fireComponents(dueDate: Date, reminderTime: Date?) -> DateComponents? {
    let calendar = Calendar.current
    var day = calendar.dateComponents([.year, .month, .day], from: dueDate)
    let time = calendar.dateComponents([.hour, .minute], from: reminderTime ?? defaultTimeToday())
    day.hour = time.hour
    day.minute = time.minute
    return day
  }

  /// 9:00 today, used when a task has no chosen time.
  static func defaultTimeToday() -> Date {
    Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: .now) ?? .now
  }

  static func cancel(taskID: UUID) {
    UNUserNotificationCenter.current()
      .removePendingNotificationRequests(withIdentifiers: [identifier(for: taskID)])
  }

  /// Re-registers every task that wants a reminder, e.g. after a restore, and
  /// removes stale reminders for tasks that no longer want one.
  static func refreshAll(_ tasks: [MemoraTask]) {
    for task in tasks { refresh(task) }
  }

  /// Identifiers in the system's pending list that no longer belong to any
  /// stored task (for example after a delete/restore crash). Pure for host tests.
  static func orphanReminderIdentifiers(in identifiers: [String],
                                        validTaskIDs: Set<UUID>) -> [String] {
    let prefix = "memora.task."
    return identifiers.filter { identifier in
      guard identifier.hasPrefix(prefix),
            let id = UUID(uuidString: String(identifier.dropFirst(prefix.count))) else { return false }
      return !validTaskIDs.contains(id)
    }
  }

  /// Cleans task reminders left behind by a crash between deleting a meeting
  /// and cancelling its moved tasks. Unrelated notification identifiers stay.
  static func cleanupOrphans(validTaskIDs: Set<UUID>) async {
    let center = UNUserNotificationCenter.current()
    let requests = await center.pendingNotificationRequests()
    let stale = orphanReminderIdentifiers(in: requests.map(\.identifier), validTaskIDs: validTaskIDs)
    guard !stale.isEmpty else { return }
    center.removePendingNotificationRequests(withIdentifiers: stale)
    center.removeDeliveredNotifications(withIdentifiers: stale)
  }

}
