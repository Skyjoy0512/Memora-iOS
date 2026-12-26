import SwiftUI

struct MeetingTasksSection: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  var showsAddAction = true
  @State private var editingTask: MemoraTask?
  @State private var isAddingTask = false

  var body: some View {
    let meetingTasks = model.tasks(forMeeting: meetingID)
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      if meetingTasks.isEmpty {
        MemoraEmptyNote("この会議からタスクは見つかりませんでした")
      } else {
        VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
          ForEach(meetingTasks) { task in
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
                TaskOwnerConfirmation(task: task)
                  .padding(.leading, MemoraSpacing.touchTarget)
              }
            }
          }
        }
      }

      if showsAddAction {
        Button("タスクを追加", icon: .textBadgePlus) {
          isAddingTask = true
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
        .accessibilityIdentifier("meeting.tasks.add")
        .accessibilityHint("この会議に関連するタスクを作成します")
      }
    }
    .sheet(item: $editingTask) { task in
      TaskEditView(task: task)
    }
    .sheet(isPresented: $isAddingTask) {
      AddTaskView(meetingID: meetingID)
    }
  }
}
