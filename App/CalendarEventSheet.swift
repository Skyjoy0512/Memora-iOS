import EventKit
import SwiftUI
import UIKit

/// One calendar event in full, with a way to start recording it and to open it
/// in the calendar app. It is read from EventKit, never stored.
struct CalendarEventSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.openURL) private var openURL
  @Environment(\.scenePhase) private var scenePhase
  var event: JournalCalendarEvent
  @State private var editing: CalendarEventEditContext?
  @State private var editUnavailable = false
  @State private var showsEditError = false

  var body: some View {
    Group {
      if let editing {
        CalendarEventEditor(editing: editing) {
          model.invalidateAICalendarContext()
          dismiss()
        } onUnavailable: {
          editingBecameUnavailable()
        }
      } else {
        details
      }
    }
    .presentationDetents(editing == nil ? [.medium, .large] : [.large])
    .interactiveDismissDisabled(editing != nil)
    .alert("編集できません", isPresented: $showsEditError) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("予定が変更・削除されたか、編集権限が変わりました。カレンダーで現在の状態を確認してください。")
    }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { recheckEditingPermission() }
    }
    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
      recheckEditingPermission()
    }
  }

  private var details: some View {
    NavigationStack {
      MemoraList {
        Section {
          header
            .memoraEnter()
        }

        Section {
          LabeledContent("時刻", value: timeText)
            .font(MemoraTypography.body)
            .memoraEnter()
          if let location = event.location, !location.isEmpty {
            LabeledContent("場所", value: location)
              .font(MemoraTypography.body)
              .memoraEnter()
          }
          LabeledContent("カレンダー", value: event.calendarTitle)
            .font(MemoraTypography.body)
            .memoraEnter()
        }

        Section {
          if offersEditing {
            Button("編集", icon: .pencil) {
              guard let context = CalendarEventEditContext(snapshot: event) else {
                editingBecameUnavailable(); return
              }
              editing = context
            }
          }
          Button("カレンダーで開く", icon: .calendar) {
            openInCalendar()
          }
        } footer: {
          if !offersEditing {
            MemoraFormFooter {
              Text("この予定はMemoraでは編集できません。カレンダーアプリで確認できます。")
            }
          }
        }
        .memoraEnter()
      }
      .navigationTitle("予定")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("完了") { dismiss() }
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        if canStartRecording {
          Button {
            startRecording()
          } label: {
            Text("録音を開始")
              .frame(maxWidth: .infinity)
          }
          .buttonStyle(MemoraButtonStyle(height: MemoraSpacing.rowMinHeight))
          .padding(.horizontal, MemoraSpacing.xl)
          .padding(.vertical, MemoraSpacing.md)
          .background(MemoraPalette.background)
          .memoraEnter()
        }
      }
    }
    .memoraScreenEntrance()
  }

  private var header: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      CalendarDateTile(date: event.start)
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text(event.title)
          .memoraDrawingTitle()
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
          .memoraTitleReveal()
        Text(headerTime)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      }
      Spacer(minLength: 0)
    }
  }

  private var headerTime: String {
    "\(UpcomingMeetingFormat.dateText(event.start)) \(timeText)"
  }

  private var offersEditing: Bool {
    event.allowsEditing && !editUnavailable && CalendarService.access == .granted
  }

  private func editingBecameUnavailable() {
    editing = nil
    editUnavailable = true
    showsEditError = true
    model.invalidateAICalendarContext()
  }

  private func recheckEditingPermission() {
    if let editing, !editing.isEditable { editingBecameUnavailable() }
    else if CalendarService.access != .granted { editUnavailable = true }
  }

  private var timeText: String {
    if event.isAllDay {
      return "終日"
    }
    return UpcomingMeetingFormat.timeRange(start: event.start, end: event.end)
  }

  /// Recording is offered from fifteen minutes before the event until it ends.
  private var canStartRecording: Bool {
    let now = Date.now
    return now >= event.start.addingTimeInterval(-15 * 60) && now <= event.end
  }

  private func startRecording() {
    let meeting = UpcomingMeeting(
      id: event.eventIdentifier,
      title: event.title,
      start: event.start,
      end: event.end
    )
    Task {
      await model.startCapture(event: meeting)
    }
    dismiss()
  }

  private func openInCalendar() {
    // calshow: opens the calendar app at the given time.
    guard let url = URL(string: "calshow:\(event.start.timeIntervalSinceReferenceDate)") else { return }
    openURL(url)
  }
}
