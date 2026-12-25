import SwiftUI

/// The coming calendar events on Home. Disconnected, empty-after-connect and a
/// real event are three distinct states; the frame's fixed sample date is never
/// shown.
struct UpcomingEventsRow: View {
  var meetings: [UpcomingMeeting]
  var access: CalendarAccess
  var onConnect: () -> Void
  var onRecordInPerson: (UpcomingMeeting, LocalImportContext) -> Void
  var onRecordOnline: (UpcomingMeeting, UUID?) -> Void

  @Environment(MemoraModel.self) private var model
  @State private var chosenMeeting: UpcomingMeeting?
  @State private var pendingAction: (() -> Void)?

  private var shownMeetings: [UpcomingMeeting] { Array(meetings.prefix(3)) }

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text("今後のイベント")
        .font(MemoraTypography.body.weight(.medium))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)

      if access == .granted {
        if shownMeetings.isEmpty {
          Text("今後のイベントはありません")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
            .padding(.vertical, MemoraSpacing.sm)
        } else {
          VStack(spacing: MemoraSpacing.sm) {
            ForEach(shownMeetings) { meeting in
              HomeCalendarEventCard(meeting: meeting) {
                chosenMeeting = meeting
              }
            }
          }
        }
      } else {
        CalendarConnectCard(action: onConnect)
      }
    }
    .padding(.horizontal, MemoraSpacing.screen)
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
