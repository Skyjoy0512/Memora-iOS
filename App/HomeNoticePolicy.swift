import Foundation

/// The single optional notice Home may place above its minutes. Choosing one
/// value keeps the cards from stacking and makes the priority testable.
enum HomeNotice: Equatable, Sendable {
  case nextEvent
  case calendarConnect
  case backup
  case nightRecap
  /// A connected calendar with nothing left today: the quiet "次は…" line.
  case noEventToday
}

enum HomeNoticePolicy {
  /// Once this many records exist, a due backup goes before the calendar
  /// invitation. Someone who never answers the invitation must still hear that
  /// their records have no copy.
  static let recordsBeforeBackupLeads = 5

  /// Priority: tonight's recap, a real event today, the calendar invitation,
  /// then the backup reminder. A granted calendar with no event today only
  /// takes the slot when nothing else needs it, so it never hides a backup
  /// reminder.
  static func select(
    isFirstRun: Bool,
    isSearching: Bool,
    isRestoring: Bool,
    calendarGranted: Bool,
    calendarConnectDismissed: Bool,
    hasTodayEvent: Bool,
    hasNightRecap: Bool,
    backupReminderDue: Bool,
    noticeDismissedThisLaunch: Bool,
    recordCount: Int = 0
  ) -> HomeNotice? {
    guard !isSearching, !isRestoring else { return nil }
    if !isFirstRun, hasNightRecap { return .nightRecap }
    if calendarGranted, hasTodayEvent { return .nextEvent }
    let offersBackup = !isFirstRun && backupReminderDue && !noticeDismissedThisLaunch
    if offersBackup, recordCount >= recordsBeforeBackupLeads { return .backup }
    // Closing one notice must not bring up the next at once.
    if !isFirstRun, !calendarGranted, !calendarConnectDismissed, !noticeDismissedThisLaunch { return .calendarConnect }
    if offersBackup { return .backup }
    if !isFirstRun, calendarGranted { return .noEventToday }
    return nil
  }
}
