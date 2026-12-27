import SwiftUI

/// Adds one stored Ask AI exchange to a project chat as two saved turns.
struct AIHistoryImportSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var spaceID: UUID

  var body: some View {
    let entries = Array(model.aiHistory.sorted { $0.createdAt > $1.createdAt }.prefix(100))
    NavigationStack {
      Group {
        if entries.isEmpty {
          MemoraEmptyState(
            illustration: .chat,
            title: "Ask AIの履歴はありません",
            message: "Ask AIで質問すると、その履歴がここに表示されます。")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(MemoraPalette.background)
        } else {
          MemoraList {
            ForEach(entries) { entry in
              Button {
                guard let id = model.importAIHistoryEntry(entry.id, projectID: spaceID) else { return }
                dismiss()
                model.openProjectChat(id)
              } label: {
                VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                  Text(entry.question)
                    .font(MemoraTypography.body.weight(.medium))
                    .foregroundStyle(MemoraPalette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                  Text(metadata(for: entry))
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text("\(entry.question)。\(entry.scopeLabel)。\(formattedDate(entry.createdAt))"))
                .accessibilityHint(Text("このフォルダのチャットに追加します"))
              }
              .buttonStyle(.plain)
            }
          }
        }
      }
      .navigationTitle("Ask AIの履歴から追加")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
    }
  }

  private func metadata(for entry: AIConversationEntry) -> String {
    "\(entry.scopeLabel) · \(formattedDate(entry.createdAt))"
  }

  private func formattedDate(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened)
      .locale(Locale(identifier: "ja_JP")))
  }
}
