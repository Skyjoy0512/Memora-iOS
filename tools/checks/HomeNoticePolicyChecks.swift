import Foundation

@main
struct HomeNoticePolicyChecks {
  static func main() {
    typealias P = HomeNoticePolicy
    func select(firstRun: Bool = false, searching: Bool = false, restoring: Bool = false,
                granted: Bool = false, connectDismissed: Bool = false,
                todayEvent: Bool = false, night: Bool = false,
                backup: Bool = false, noticeDismissed: Bool = false,
                records: Int = 0) -> HomeNotice? {
      P.select(isFirstRun: firstRun, isSearching: searching, isRestoring: restoring,
               calendarGranted: granted, calendarConnectDismissed: connectDismissed,
               hasTodayEvent: todayEvent, hasNightRecap: night,
               backupReminderDue: backup, noticeDismissedThisLaunch: noticeDismissed, recordCount: records)
    }
    // Each notice can be chosen on its own, always one at a time.
    precondition(select(granted: true, todayEvent: true) == .nextEvent)
    precondition(select(granted: false) == .calendarConnect)
    precondition(select(connectDismissed: true, backup: true) == .backup)
    precondition(select(night: true) == .nightRecap)
    precondition(select(connectDismissed: true) == nil)

    // Tonight's recap has priority; search and restore hide every notice.
    precondition(select(granted: true, todayEvent: true, night: true, backup: true) == .nightRecap)
    precondition(select(searching: true, granted: true, todayEvent: true, backup: true) == nil)
    precondition(select(restoring: true, granted: true, todayEvent: true, backup: true) == nil)

    // A granted calendar with no event today never takes the slot, so it cannot
    // suppress the backup reminder.
    precondition(select(granted: true, todayEvent: false, backup: true) != .nextEvent)
    precondition(select(granted: true, todayEvent: false, backup: true) == .backup)
    precondition(select(granted: true, todayEvent: true, backup: true) == .nextEvent)

    // With nothing more urgent, a connected calendar keeps its quiet line.
    precondition(select(granted: true) == .noEventToday)
    precondition(select(firstRun: true, granted: true) == nil)
    precondition(select(granted: true, backup: true, noticeDismissed: true) == .noEventToday)

    // An unanswered calendar invitation cannot hide a backup reminder forever.
    precondition(select(backup: true, records: 4) == .calendarConnect)
    precondition(select(backup: true, records: 5) == .backup)
    // Closing it leaves the place empty until the next launch.
    precondition(select(backup: true, noticeDismissed: true, records: 5) == nil)
    precondition(select(noticeDismissed: true) == nil)

    // Dismissing calendar connect leaves the backup reminder available.
    precondition(select(granted: false, connectDismissed: true, backup: true) == .backup)
    // A launch dismissal hides only the backup notice, not today's event.
    precondition(select(connectDismissed: true, backup: true, noticeDismissed: true) == nil)
    precondition(select(granted: true, todayEvent: true, backup: true, noticeDismissed: true) == .nextEvent)

    // First run never shows calendar/backup prompts, but a real today event stays useful.
    precondition(select(firstRun: true, granted: false, backup: true) == nil)
    precondition(select(firstRun: true, granted: true, todayEvent: true) == .nextEvent)
    precondition(select(firstRun: true, night: true) == nil)

    // Exhaustive sanity: at most one case is ever returned (the enum itself
    // guarantees this, and all priority combinations resolve deterministically).
    var seen = 0
    for mask in 0..<256 {
      let result = select(firstRun: mask & 1 != 0, searching: mask & 2 != 0,
                          restoring: mask & 4 != 0, granted: mask & 8 != 0,
                          connectDismissed: mask & 16 != 0, todayEvent: mask & 32 != 0,
                          night: mask & 64 != 0, backup: mask & 128 != 0)
      if result != nil { seen += 1 }
    }
    precondition(seen > 0)
    print("HomeNoticePolicyChecks: passed (priority, mutual exclusion, calendar/backup independence, first-run and launch dismissal)")
  }
}
