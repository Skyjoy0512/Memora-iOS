import SwiftUI

struct MeetingTasksSection: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var meetingID: UUID
  @State private var editingTask: MemoraTask?
  @State private var showsCompleted = false

  var body: some View {
    let meetingTasks = model.tasksBelowOwnStrip(inMeeting: meetingID)
    let activeTasks = meetingTasks.filter { !$0.isCompleted }
    let firstDraftStep = model.taskDraftCandidates(meetingID: meetingID).first?.id
    let completedTasks = meetingTasks.filter(\.isCompleted)
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      if meetingTasks.isEmpty {
        MemoraEmptyNote("この会議からタスクは見つかりませんでした")
      } else {
        if !activeTasks.isEmpty {
          VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
            ForEach(activeTasks) { task in
              VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
                taskRow(task)
                if model.isOwnTask(task) {
                  TaskDraftRow(task: task, offersChoice: task.id == firstDraftStep)
                    .padding(.leading, MemoraSpacing.touchTarget - MinutesLayout.checkTouchOverlap)
                }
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
  }

  private func otherOwner(of task: MemoraTask) -> String? {
    let name = task.assignee?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    return name.isEmpty || model.isOwnTask(task) || task.ownerNeedsConfirmation == true ? nil : name
  }

  private func photo(of name: String?) -> Data? {
    name.flatMap { name in model.participants(in: meetingID).first { $0.name == name }?.photoData }
  }

  private func taskRow(_ task: MemoraTask) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      MeetingTaskSummaryRow(task: task, owner: otherOwner(of: task),
                            ownerPhoto: photo(of: otherOwner(of: task)), onToggle: {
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
