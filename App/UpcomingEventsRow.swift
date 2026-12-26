import SwiftUI

/// The one calendar card on Home. Disconnected, a real event and a day with
/// nothing left are distinct states. Only the nearest event is shown; the
/// fixed sample date is never drawn.
struct UpcomingEventsRow: View {
  var meetings: [UpcomingMeeting]
  var access: CalendarAccess
  var connectDismissed: Bool
  var onConnect: () -> Void
  var onDismissConnect: () -> Void
  var onRecordInPerson: (UpcomingMeeting, LocalImportContext) -> Void
  var onRecordOnline: (UpcomingMeeting, UUID?) -> Void

  @Environment(MemoraModel.self) private var model
  @State private var chosenMeeting: UpcomingMeeting?
  @State private var pendingAction: (() -> Void)?

  private var nearestTodayEvent: UpcomingMeeting? {
    let calendar = Calendar.current
    return meetings.first { calendar.isDateInToday($0.start) }
  }

  var body: some View {
    Group {
      if access == .granted {
        if let event = nearestTodayEvent {
          HomeCalendarEventCard(meeting: event) {
            chosenMeeting = event
          }
          .padding(.horizontal, MemoraSpacing.xs)
        } else {
          HomeCalendarNoEventRow(next: meetings.first)
            .padding(.horizontal, MemoraSpacing.xs)
        }
      } else if !connectDismissed {
        CalendarConnectCard(onConnect: onConnect, onDismiss: onDismissConnect)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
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

  private func finishDismissal() {
    let action = pendingAction
    pendingAction = nil
    action?()
  }
}
