import SwiftUI

/// The first thing under a record's cover: what the person themselves has to
/// do. Everyone else's homework stays further down with the summary.
struct MeetingOwnTasksStrip: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  @State private var editingTask: MemoraTask?
  @State private var isReviewing = false

  var body: some View {
    let mine = model.tasksShown(inMeeting: meetingID).filter { model.isOwnTask($0) && !$0.isCompleted }
    let firstDraftStep = model.taskDraftCandidates(meetingID: meetingID).first?.id
    let waiting = model.tasksToConfirm(in: meetingID)
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      if !mine.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          if mine.count > 1 {
            Text("自分の宿題は\(mine.count)つ")
              .font(MemoraTypography.metadata)
              .opacity(0.72)
              .padding(.top, MemoraSpacing.xs)
          }
          ForEach(mine.prefix(3)) { task in
            VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
              row(task, isOnly: mine.count == 1)
              TaskDraftRow(task: task, offersChoice: task.id == firstDraftStep)
                .padding(.leading, MemoraSpacing.touchTarget - MinutesLayout.checkTouchOverlap)
            }
          }
          if mine.count > 3 {
            Text("ほか\(mine.count - 3)つは「次にすること」にあります")
              .font(MemoraTypography.metadata)
              .opacity(0.72)
              .padding(.bottom, MemoraSpacing.xs)
          }
        }
        .foregroundStyle(MemoraPalette.actionLabel)
        .padding(.horizontal, MemoraSpacing.lg)
        .padding(.vertical, MemoraSpacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MemoraPalette.action, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("自分の宿題")
      }
      if !waiting.isEmpty {
        Button {
          InteractionFeedback.shared.send(.tap)
          isReviewing = true
        } label: {
          HStack(spacing: MemoraSpacing.md) {
            Text("自分のものか確かめる")
              .font(MemoraTypography.secondary.weight(.medium))
            Spacer(minLength: MemoraSpacing.sm)
            Text("\(waiting.count)件")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.memoraQuiet)
            MemoraDisclosureArrow()
          }
          .foregroundStyle(MemoraPalette.textPrimary)
          .padding(.horizontal, MemoraSpacing.lg)
          .frame(minHeight: MemoraSpacing.rowMinHeight)
          .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
          .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
        }
        .buttonStyle(MemoraRowButtonStyle())
        .accessibilityIdentifier("meeting.ownTasks.confirm")
      }
    }
    .animation(reduceMotion ? nil : MemoraMotion.control, value: mine.map(\.id))
    .sheet(item: $editingTask) { TaskEditView(task: $0) }
    .sheet(isPresented: $isReviewing) { TaskOwnerReviewView(meetingID: meetingID) }
  }

  private func row(_ task: MemoraTask, isOnly: Bool) -> some View {
    let due = task.dueDate.map { MemoraFormat.dueDate($0) }
    return HStack(alignment: .center, spacing: MemoraSpacing.xs) {
      Button {
        model.toggleTask(task.id)
        InteractionFeedback.shared.send(.selection)
      } label: {
        MemoraCheckCircle(isOn: task.isCompleted, size: 23)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(task.title)を完了にする")
      Button {
        InteractionFeedback.shared.send(.tap)
        editingTask = task
      } label: {
        let layout = typeSize.isAccessibilitySize
          ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.xs))
          : AnyLayout(HStackLayout(alignment: .center, spacing: MemoraSpacing.md))
        layout {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(task.title)
              .font(MemoraTypography.rowTitle)
            if isOnly || task.trail?.earlierDueDate != nil {
              Text(note(task, isOnly: isOnly))
                .font(MemoraTypography.metadata)
                .opacity(0.72)
            }
          }
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          if let due {
            Text(due)
              .font(MemoraTypography.secondary.weight(.semibold))
              .monospacedDigit()
          }
        }
        .frame(minHeight: MemoraSpacing.rowMinHeight)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityHint("タスクを編集します")
    }
  }

  private func note(_ task: MemoraTask, isOnly: Bool) -> String {
    if let earlier = task.trail?.earlierDueDate { return "\(MemoraFormat.dueDate(earlier))から変わった" }
    return isOnly ? "自分の宿題はこの1つ" : ""
  }
}
