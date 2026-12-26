import SwiftUI

/// Asks before the agent changes anything, and says exactly what will change.
struct AgentApprovalCard: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var approval: AgentApproval
  @State private var showsSheet = false

  static func matchesExistingTask(_ draft: AgentTaskDraft, in tasks: [MemoraTask]) -> Bool {
    let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
    return tasks.contains { task in
      !task.isCompleted && task.title == title && task.detail == draft.detail
        && (task.assignee ?? "") == draft.assignee && task.meetingID == draft.meetingID
        && task.dueDate == draft.dueDate
    }
  }

  var body: some View {
    Group {
      if approval.taskDrafts != nil {
        taskCard
      } else {
        confirmationCard
      }
    }
    .sheet(isPresented: $showsSheet) {
      AgentApprovalSheet(approval: approval)
    }
  }

  private var taskTitle: String {
    approval.taskDrafts == nil ? approval.title : "タスクを\(selectableCount)件追加"
  }

  private var selectableCount: Int {
    approval.taskDrafts?.filter {
      $0.isSelected && !Self.matchesExistingTask($0, in: model.tasks)
    }.count ?? 0
  }

  private var taskCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Label(taskTitle, icon: approval.icon)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)

      if let drafts = approval.taskDrafts {
        AgentTaskDraftList(drafts: drafts) { draft in model.editAgentTaskDraft(draft, approvalID: approval.id) }
      }

      HStack(spacing: MemoraSpacing.md) {
        Button {
          guard model.pendingAgentApproval?.id == approval.id else { return }
          InteractionFeedback.shared.send(.selection)
          model.resolveAgentApproval(false, approvalID: approval.id)
        } label: {
          Text("やめる")
            .font(MemoraTypography.body.weight(.semibold))
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(MemoraPalette.selection, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)

        Button {
          confirmTaskApproval()
        } label: {
          Text(approval.confirmTitle)
            .font(MemoraTypography.body.weight(.semibold))
            .foregroundStyle(MemoraPalette.actionLabel)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(MemoraPalette.action, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(selectableCount == 0 || approval.taskDrafts.map { !$0.allSatisfy(\.isValid) } ?? false)
      }
    }
    .disabled(model.pendingAgentApproval?.id != approval.id)
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(
      MemoraPalette.card,
      in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .stroke(MemoraPalette.border, lineWidth: 1)
    }
  }

  private var confirmationCard: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Label(approval.title, icon: approval.icon)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
      if !approval.lines.isEmpty {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          ForEach(Array(approval.lines.prefix(2).enumerated()), id: \.offset) { _, line in
            Text(line)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
              .fixedSize(horizontal: false, vertical: true)
              .lineLimit(2)
          }
        }
      }
      Button {
        InteractionFeedback.shared.send(.tap)
        showsSheet = true
      } label: {
        Text("確認する")
          .font(MemoraTypography.body.weight(.semibold))
          .foregroundStyle(MemoraPalette.actionLabel)
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget)
          .background(MemoraPalette.action, in: Capsule())
          .contentShape(Capsule())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(approval.title)を確認する")
    }
    .disabled(model.pendingAgentApproval?.id != approval.id)
    .padding(MemoraSpacing.lg)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(MemoraPalette.card, in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .stroke(MemoraPalette.border, lineWidth: 1)
    }
  }

  private func confirmTaskApproval() {
    guard model.pendingAgentApproval?.id == approval.id else { return }
    if let drafts = approval.taskDrafts {
      for draft in drafts where Self.matchesExistingTask(draft, in: model.tasks) {
        var skipped = draft
        skipped.isSelected = false
        model.editAgentTaskDraft(skipped, approvalID: approval.id)
      }
    }
    InteractionFeedback.shared.send(.selection)
    model.resolveAgentApproval(true, approvalID: approval.id)
  }
}

