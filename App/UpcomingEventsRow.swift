import SwiftUI

/// The one calendar card on Home. Disconnected, a real event, tomorrow's
/// next meeting, a finished day, a free weekday and a weekend are distinct
/// states. Only real calendar entries are used; a fixed sample date is never drawn.
struct UpcomingEventsRow: View {
  var meetings: [UpcomingMeeting]
  var todayMeetings: [UpcomingMeeting] = []
  var nowOverride: Date? = nil
  var access: CalendarAccess
  var connectDismissed: Bool
  var onConnect: () -> Void
  var onDismissConnect: () -> Void
  var onRecordInPerson: (UpcomingMeeting, LocalImportContext) -> Void
  var onRecordOnline: (UpcomingMeeting, UUID?) -> Void
  var onRecord: (() -> Void)? = nil

  @Environment(MemoraModel.self) private var model
  @State private var chosenMeeting: UpcomingMeeting?
  @State private var pendingAction: (() -> Void)?
  /// Resolved once per event, so redrawing Home does not query EventKit again.
  @State private var eventFolderID: UUID?
  @State private var briefLines: [String] = []

  private var nearestTodayEvent: UpcomingMeeting? {
    let calendar = Calendar.current
    return meetings.first { calendar.isDate($0.start, inSameDayAs: nowOverride ?? .now) }
  }

  private var briefKey: String {
    "\(nearestTodayEvent?.id ?? "")-\(model.collectionSearchRevision)-\(model.tasksRevision)"
  }

  var body: some View {
    TimelineView(.periodic(from: .now, by: 30)) { context in
      calendarContent(now: nowOverride ?? context.date)
    }
    .task(id: nearestTodayEvent?.id) {
      eventFolderID = nearestTodayEvent.flatMap { model.autoFilingFolder(forEventID: $0.id) }
    }
    // A finished task or a new note changes what is left from last time.
    .task(id: briefKey) {
      briefLines = nearestTodayEvent
        .flatMap { model.meetingBrief(for: $0) }?
        .homeLines(ownTasks: model.ownTasks) ?? []
    }
    .sheet(item: $chosenMeeting, onDismiss: finishDismissal) { meeting in
      RecordingMethodSheet(meeting: meeting, onChoose: { method, folderID in
        let context = LocalImportContext(projectID: folderID, in: model)
        pendingAction = {
          guard let context, context.isCurrent(in: model) else {
            model.recordingErrorMessage = "この保存先では録音できません。画面を開き直してください。"
            return
          }
          switch method {
          case .inPerson: onRecordInPerson(meeting, context)
          case .online:
            if FeatureFlags.isOnlineMeetingCaptureEnabled { onRecordOnline(meeting, folderID) }
          }
        }
        chosenMeeting = nil
      }, onOpenRecord: { recordID in
        let generation = model.aiWorkspaceGeneration
        pendingAction = {
          guard model.aiWorkspaceGeneration == generation else { return }
          model.push(.meeting(recordID))
        }
        chosenMeeting = nil
      })
    }
  }

  @ViewBuilder
  private func calendarContent(now: Date) -> some View {
    let calendar = Calendar.current
    let isToday = { (date: Date) in calendar.isDate(date, inSameDayAs: now) }
    let tomorrow = calendar.date(byAdding: .day, value: 1, to: now) ?? now
    let today = todayMeetings.isEmpty ? meetings.filter { isToday($0.start) } : todayMeetings
    let futureToday = meetings.filter { isToday($0.start) && $0.end > now }
    let nextFuture = meetings.filter { $0.start >= now || $0.end > now }
      .sorted { $0.start < $1.start }
      .first
    Group {
      if access == .granted {
        if let event = futureToday.first {
          let folder = eventFolderID.flatMap { model.space(id: $0) }
          HomeCalendarEventCard(meeting: event, tone: model.tone(forFolder: folder?.id),
                                symbol: folder?.symbol,
                                briefLines: event.id == nearestTodayEvent?.id ? briefLines : []) {
            chosenMeeting = event
          }
          .padding(.horizontal, MemoraSpacing.xs)
        } else if !today.isEmpty, today.allSatisfy({ $0.end <= now }) {
          let duration = today.reduce(0) { $0 + max(0, $1.end.timeIntervalSince($1.start)) }
          let ownTasks = model.ownTasks.filter { task in
            guard !task.isCompleted else { return false }
            guard let meetingID = task.meetingID, let meeting = model.meeting(id: meetingID) else { return false }
            return isToday(meeting.createdAt)
          }.count
          HomeCalendarDayCard(
            kind: .ended(count: today.count, duration: duration, ownTasks: ownTasks, next: nextFuture),
            now: now,
            onPrepare: { chosenMeeting = $0 },
            onRecord: { onRecord?() }
          )
          .padding(.horizontal, MemoraSpacing.xs)
        } else if let next = nextFuture, calendar.isDate(next.start, inSameDayAs: tomorrow) {
          // Before the weekend card: a Saturday with a meeting on Sunday is not
          // a week without plans.
          HomeCalendarDayCard(kind: .next(next), now: now,
            onPrepare: { chosenMeeting = $0 }, onRecord: { onRecord?() })
            .padding(.horizontal, MemoraSpacing.xs)
        } else if calendar.isDateInWeekend(now), today.isEmpty {
          HomeCalendarDayCard(kind: .dayOff, now: now,
            onPrepare: { chosenMeeting = $0 }, onRecord: { onRecord?() })
            .padding(.horizontal, MemoraSpacing.xs)
        } else if let next = nextFuture {
          HomeCalendarDayCard(kind: .freeDay(next: next), now: now,
            onPrepare: { chosenMeeting = $0 }, onRecord: { onRecord?() })
            .padding(.horizontal, MemoraSpacing.xs)
        } else {
          HomeCalendarDayCard(kind: .freeDay(next: nil), now: now,
            onPrepare: { chosenMeeting = $0 }, onRecord: { onRecord?() })
            .padding(.horizontal, MemoraSpacing.xs)
        }
      } else if !connectDismissed {
        CalendarConnectCard(onConnect: onConnect, onDismiss: onDismissConnect)
          .padding(.horizontal, MemoraSpacing.xs)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func finishDismissal() {
    let action = pendingAction
    pendingAction = nil
    action?()
  }
}
