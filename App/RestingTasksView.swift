import SwiftUI

/// Tasks nobody has touched for two weeks. Nothing is deleted by itself.
struct RestingTasksView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    let resting = model.restingTasks
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          if resting.isEmpty {
            MemoraEmptyState(illustration: .done, title: "止まっているタスクはありません", message: "残りは、一覧にあります。")
              .padding(.top, MemoraSpacing.section)
          } else {
            Text("2週間さわっていないものです。消えることはありません。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
            ForEach(resting) { task in
              row(task)
                .transition(.opacity)
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, MemoraSpacing.section)
        .animation(reduceMotion ? nil : MemoraMotion.control, value: resting.map(\.id))
      }
      .background(MemoraPalette.background)
      .navigationTitle("しばらく動いていない")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
  }

  private func row(_ task: MemoraTask) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(task.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
        if let note = note(task) {
          Text(note)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .fixedSize(horizontal: false, vertical: true)
      .accessibilityElement(children: .combine)
      FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
        Button("まだやる") { InteractionFeedback.shared.send(model.keepTaskMoving(task.id) ? .selection : .error) }
          .accessibilityLabel("\(task.title)は、まだやる")
        Button("終わった") {
          model.toggleTask(task.id)
          InteractionFeedback.shared.send(.selection)
        }
        .accessibilityLabel("\(task.title)は、終わった")
        Button("消す") {
          InteractionFeedback.shared.send(.tap)
          model.deleteTask(task.id)
        }
        .accessibilityLabel("\(task.title)を消す")
      }
      .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 44))
    }
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
  }

  private func note(_ task: MemoraTask) -> String? {
    let title = task.meetingID.flatMap { model.meetingTitles[$0] }
    let due = task.dueDate.map { "\(MemoraFormat.dueDate($0))まで" }
    let parts = [due, title].compactMap(\.self)
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}
