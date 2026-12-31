import Foundation
import UserNotifications

extension MemoraModel {
  /// Called with the calendar's coming events. Keeps the next meeting that has
  /// an earlier note for Ask AI, and replaces the notice before it.
  func updateNextMeeting(from events: [UpcomingMeeting], now: Date = .now) {
    let event = events.filter { $0.start > now }.min { $0.start < $1.start }
    let brief = event.flatMap { meetingBrief(for: $0) }
    let note = event.flatMap { event in
      brief.map { NextMeetingNote(eventID: event.id, title: event.title, start: event.start, recordID: $0.lastMeeting.id) }
    }
    if nextMeetingNote != note { nextMeetingNote = note }

    let own = Set(ownTasks.map(\.id))
    let content: DailyNotice.Content? = if let event, let brief, isNoticeOn(DailyNotice.beforeMeetingKey) {
      DailyNotice.beforeMeeting(title: event.title, start: event.start,
        openQuestions: brief.currentOpenQuestions.isEmpty ? brief.openQuestions : brief.currentOpenQuestions,
        ownTasks: brief.openTasks.filter { own.contains($0.id) }.count,
        isLocked: UserDefaults.standard.bool(forKey: "memora.appLock"), now: now)
    } else { nil }
    replaceNotice(DailyNotice.meetingIdentifier, kind: "meeting", with: content)

    let calendar = Calendar.current
    let tomorrow = events.first { event in
      calendar.date(byAdding: .day, value: 1, to: now).map { day in calendar.isDate(event.start, inSameDayAs: day) } == true
    }
    refreshEveningNotice(tomorrow: tomorrow?.start, now: now)
  }

  /// Counts what the day already holds. It runs each time the app is left, so
  /// the evening's words match the records on this iPhone.
  func refreshEveningNotice(tomorrow: Date? = nil, now: Date = .now) {
    guard isNoticeOn(DailyNotice.eveningKey) else {
      replaceNotice(DailyNotice.eveningIdentifier, kind: "evening", with: nil)
      return
    }
    if let tomorrow { tomorrowFirstEvent = tomorrow }
    let calendar = Calendar.current
    let recorded = meetings.filter {
      calendar.isDate($0.createdAt, inSameDayAs: now) && !SampleContent.isSample(meetingID: $0.id)
    }.count
    let finished = ownTasks.filter {
      $0.isCompleted && $0.completedAt.map { calendar.isDate($0, inSameDayAs: now) } == true
    }.count
    let stored = UserDefaults.standard.object(forKey: JournalPreferences.recapTimeMinutesKey) as? Int
    let first = tomorrowFirstEvent.flatMap { date in
      calendar.date(byAdding: .day, value: 1, to: now).map { calendar.isDate(date, inSameDayAs: $0) } == true ? date : nil
    }
    replaceNotice(DailyNotice.eveningIdentifier, kind: "evening",
      with: DailyNotice.evening(meetings: recorded, finished: finished, tomorrow: first,
        minutes: stored ?? JournalPreferences.defaultRecapTimeMinutes, now: now))
  }

  private func isNoticeOn(_ key: String) -> Bool {
    UserDefaults.standard.bool(forKey: key) && currentTeamID == nil && !isRestoring
  }

  private func replaceNotice(_ identifier: String, kind: String, with content: DailyNotice.Content?) {
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [identifier])
    guard let content else { return }
    let message = UNMutableNotificationContent()
    message.title = content.title
    message.body = content.body
    message.sound = .default
    message.userInfo = [DailyNotice.kindKey: kind]
    let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: content.fireDate)
    center.add(UNNotificationRequest(identifier: identifier, content: message,
      trigger: UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)))
  }

  /// The notice before a meeting opens Home, where its card is; the evening
  /// one opens today's journal.
  func openDailyNotice(_ kind: String) {
    if kind == "evening" {
      journalSelectedDate = Calendar.current.startOfDay(for: .now)
      journalMode = .day
      selectedTab = .journal
    } else {
      selectedTab = .home
    }
  }
}
