import SwiftUI

/// The homework that waits for an answer. Nothing here is on the task list.
struct TaskOwnerReviewView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  /// One record's homework, or everything that waits.
  var meetingID: UUID?
  @State private var player = AudioPlayerService()

  var body: some View {
    let waiting = model.tasksToConfirm(in: meetingID)
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.md) {
          if waiting.isEmpty {
            MemoraEmptyState(illustration: .done, title: "確かめるものはありません",
              message: "自分の宿題だけが、一覧に入っています。")
              .padding(.top, MemoraSpacing.section)
          } else {
            Text("決めるまで、一覧には入りません。")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
            ForEach(waiting) { task in
              TaskOwnerQuestion(task: task, player: player)
                .padding(MemoraSpacing.lg)
                .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
                .transition(.opacity)
            }
          }
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, MemoraSpacing.section)
        .animation(reduceMotion ? nil : MemoraMotion.control, value: waiting.map(\.id))
      }
      .background(MemoraPalette.background)
      .navigationTitle("自分のものですか？")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .memoraSheet(MemoraSheetConfiguration(detents: [.large]))
    .onDisappear { player.stop() }
  }
}
