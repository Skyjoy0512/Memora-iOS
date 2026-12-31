import SwiftUI

/// 二人の間で残っていること: what each took on and what is still open, so the
/// next conversation can start from it.
struct PersonBetweenCard: View {
  @Environment(MemoraModel.self) private var model
  var person: Person
  var tasks: [MemoraTask]
  var questions: [PersonPage.Question]
  var edit: (MemoraTask) -> Void

  var body: some View {
    let owned = Set(TaskOwnership.ownedTasks(tasks, names: model.ownerNames).map(\.id))
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(tasks.enumerated()), id: \.element.id) { index, task in
        if index > 0 { MemoraRowDivider() }
        promise(task, owner: owned.contains(task.id) ? "自分が引き受けた"
          : task.relationships.assigneePersonID == person.id ? "\(PersonPage.called(person.name))が引き受けた" : "担当はまだ決まっていない")
      }
      ForEach(Array(questions.enumerated()), id: \.element.id) { index, question in
        if index > 0 || !tasks.isEmpty { MemoraRowDivider() }
        open(question)
      }
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.xs)
    .memoraCard()
  }

  private func promise(_ task: MemoraTask, owner: String) -> some View {
    HStack(alignment: .top, spacing: MemoraSpacing.sm) {
      Button {
        model.toggleTask(task.id)
        InteractionFeedback.shared.send(.selection)
      } label: {
        MemoraCheckCircle(isOn: task.isCompleted, size: 23)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(task.title)を完了にする")
      Button {
        InteractionFeedback.shared.send(.tap)
        edit(task)
      } label: {
        row(task.title, detail: [owner, task.dueDate.map { MinutesDateFormat.shortDate($0) + "まで" }].compactMap { $0 }.joined(separator: " · "))
      }
      .buttonStyle(.plain)
      .accessibilityHint("タスクを編集します")
    }
    .padding(.vertical, MemoraSpacing.xs)
  }

  private func open(_ question: PersonPage.Question) -> some View {
    Button {
      guard let id = question.meetingIDs.first else { return }
      InteractionFeedback.shared.send(.tap)
      model.push(.meeting(id))
    } label: {
      HStack(alignment: .top, spacing: MemoraSpacing.sm) {
        // The same dotted ring the pictures use for "not decided".
        Circle()
          .strokeBorder(MemoraPalette.textSecondary, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
          .frame(width: 21, height: 21)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .accessibilityHidden(true)
        row(question.text, detail: question.meetingIDs.count > 1
          ? "まだ決まっていない · \(question.meetingIDs.count)回話した" : "まだ決まっていない")
      }
    }
    .buttonStyle(.plain)
    .padding(.vertical, MemoraSpacing.xs)
    .accessibilityHint("話したノートを開きます")
  }

  private func row(_ title: String, detail: String) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
      Text(title)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
      Text(detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
    }
    .multilineTextAlignment(.leading)
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
    .contentShape(Rectangle())
  }
}
