import Foundation

/// The single optional notice Home may place above its minutes. Choosing one
/// value keeps the cards from stacking and makes the priority testable.
enum HomeNotice: Equatable, Sendable {
  case nextEvent
  case calendarConnect
  case backup
  case nightRecap
}

enum HomeNoticePolicy {
  /// Priority: tonight's recap, a real event today, the calendar invitation,
  /// then the backup reminder. A granted calendar with no event today never
  /// takes the slot, so it cannot suppress backup reminders indefinitely.
  static func select(
    isFirstRun: Bool,
    isSearching: Bool,
    isRestoring: Bool,
    calendarGranted: Bool,
    calendarConnectDismissed: Bool,
    hasTodayEvent: Bool,
    hasNightRecap: Bool,
    backupReminderDue: Bool,
    noticeDismissedThisLaunch: Bool
  ) -> HomeNotice? {
    guard !isSearching, !isRestoring else { return nil }
    if !isFirstRun, hasNightRecap { return .nightRecap }
    if calendarGranted, hasTodayEvent { return .nextEvent }
    if !isFirstRun, !calendarGranted, !calendarConnectDismissed { return .calendarConnect }
    if !isFirstRun, backupReminderDue, !noticeDismissedThisLaunch { return .backup }
    return nil
  }
}
