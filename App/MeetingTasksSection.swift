import SwiftUI

struct MeetingTasksSection: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var editingTask: MemoraTask?
  @State private var showsCompleted = false

  var body: some View {
    let meetingTasks = model.tasksShown(inMeeting: meetingID)
    let activeTasks = meetingTasks.filter { !$0.isCompleted }
    let completedTasks = meetingTasks.filter(\.isCompleted)
    let firstDraftStep = model.taskDraftCandidates(meetingID: meetingID).first?.id
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      if meetingTasks.isEmpty {
        MemoraEmptyNote("この会議からタスクは見つかりませんでした")
      } else {
        if !activeTasks.isEmpty {
          VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
            ForEach(activeTasks) { task in
              VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
                taskRow(task)
                TaskDraftRow(task: task, offersChoice: task.id == firstDraftStep)
                  .padding(.leading, MemoraSpacing.touchTarget - MinutesLayout.checkTouchOverlap)
              }
            }
          }
        }
        if !completedTasks.isEmpty {
          Button {
            withAnimation(reduceMotion ? nil : MemoraMotion.control) {
              showsCompleted.toggle()
            }
          } label: {
            HStack(spacing: MemoraSpacing.sm) {
              Text("完了 \(completedTasks.count)件")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
              Spacer(minLength: 0)
              MemoraDisclosureArrow()
                .rotationEffect(.degrees(showsCompleted ? 90 : 0))
            }
            .frame(minHeight: MemoraSpacing.touchTarget)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("完了 \(completedTasks.count)件")
          .accessibilityValue(showsCompleted ? "開いています" : "閉じています")
          .accessibilityHint(showsCompleted ? "完了したタスクを閉じます" : "完了したタスクを開きます")

          if showsCompleted {
            VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
              ForEach(completedTasks) { task in
                taskRow(task)
              }
            }
          }
        }
      }
    }
    .sheet(item: $editingTask) { task in
      TaskEditView(task: task)
    }
    .task(id: meetingID) { model.prepareTaskDrafts(meetingID: meetingID) }
  }

  private func taskRow(_ task: MemoraTask) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      MeetingTaskSummaryRow(task: task, onToggle: {
        withAnimation(reduceMotion ? nil : .snappy) {
          model.toggleTask(task.id)
        }
        let updated = model.tasks.first { $0.id == task.id }
        InteractionFeedback.shared.send(updated?.isCompleted == !task.isCompleted ? .selection : .error)
      }, onOpen: {
        InteractionFeedback.shared.send(.tap)
        editingTask = task
      })
      if task.ownerNeedsConfirmation == true {
        TaskOwnerQuestion(task: task, showsTitle: false)
          .padding(.leading, MemoraSpacing.touchTarget)
      }
    }
  }
}
