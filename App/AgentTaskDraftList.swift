import SwiftUI

struct AgentTaskDraftList: View {
  @Environment(MemoraModel.self) private var model
  var drafts: [AgentTaskDraft]
  var update: (AgentTaskDraft) -> Void
  @State private var editingDraft: AgentTaskDraft?

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      ForEach(drafts) { draft in
        Row(draft: draft, update: update, onEdit: { editingDraft = draft })
      }
    }
    .foregroundStyle(MemoraPalette.textPrimary)
    .tint(MemoraPalette.textPrimary)
    .sheet(item: $editingDraft) { draft in AgentTaskDraftEditor(draft: draft, save: update) }
  }
}


extension AgentTaskDraftList {
  /// One candidate row shared by the inline approval and the task sheet.
  struct Row: View {
    @Environment(MemoraModel.self) private var model
    var draft: AgentTaskDraft
    var update: (AgentTaskDraft) -> Void
    var onEdit: () -> Void

    private var isRegistered: Bool {
      AgentApprovalCard.matchesExistingTask(draft, in: model.tasks)
    }

    private var isOn: Bool {
      draft.isSelected && !isRegistered
    }

    var body: some View {
      HStack(alignment: .top, spacing: MemoraSpacing.xs) {
        Toggle(isOn: Binding(get: { isOn }, set: { selected in
          guard !isRegistered else { return }
          var edited = draft
          edited.isSelected = selected
          update(edited)
        })) {
          HStack(alignment: .top, spacing: MemoraSpacing.md) {
            Image(icon: isOn ? .checkmarkCircleFill : .circle, size: 24)
              .foregroundStyle(isOn ? MemoraPalette.textPrimary : MemoraPalette.textSecondary)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text(draft.title)
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
              HStack(spacing: MemoraSpacing.xs) {
                Text(subtitle)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .fixedSize(horizontal: false, vertical: true)
                if !draft.assignee.trimmingCharacters(in: .whitespaces).isEmpty {
                  PersonAvatar(name: draft.assignee, size: 20)
                }
              }
              if !draft.detail.isEmpty {
                Text(draft.detail)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
              }
            }
            Spacer(minLength: 0)
          }
          .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
          .contentShape(Rectangle())
        }
        .toggleStyle(.button)
        .buttonStyle(.plain)
        .accessibilityLabel(draft.title)
        .accessibilityValue(isRegistered ? "登録済み" : isOn ? "選択済み" : "未選択")
        .accessibilityHint("選択した候補だけを登録します")

        Button("編集", icon: .pencil) { onEdit() }
          .labelStyle(.iconOnly)
          .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
          .accessibilityLabel("\(draft.title)を編集")
      }
    }

    private var subtitle: String {
      if isRegistered { return "もう登録されています" }
      let assignee = draft.assignee.trimmingCharacters(in: .whitespaces)
      let due = draft.dueDate.map { Row.dueFormatter.string(from: $0) }
      let parts = [assignee.isEmpty ? nil : assignee, due].compactMap { $0 }
      return parts.isEmpty ? "担当と期限はまだ" : parts.joined(separator: " · ")
    }

    private static let dueFormatter: DateFormatter = {
      let formatter = DateFormatter()
      formatter.locale = Locale(identifier: "ja_JP")
      formatter.calendar = Calendar(identifier: .gregorian)
      formatter.dateFormat = "M/d(E)"
      return formatter
    }()
  }
}
