import SwiftUI

/// One next step in the summary and source lists: circle, title, then the
/// assignee and due date on the line beneath.
struct MeetingTaskSummaryRow: View {
  var task: MemoraTask
  var onToggle: () -> Void
  var onOpen: () -> Void

  var body: some View {
    let assignee = task.assignee?.trimmingCharacters(in: .whitespacesAndNewlines)
    let dueText = task.dueDate.map { MinutesDateFormat.shortDate($0) }
    let metadataText = metadata(assignee: assignee, dueText: dueText)
    let overdue = task.isCompleted == false && (task.dueDate.map { $0 < Calendar.current.startOfDay(for: .now) } ?? false)
    HStack(alignment: metadataText == nil ? .center : .top, spacing: 0) {
      Button(action: onToggle) {
        MemoraCheckCircle(isOn: task.isCompleted, size: MinutesLayout.checkCircle)
          .foregroundStyle(task.isCompleted ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("\(task.title)を\(task.isCompleted ? "未完了に戻す" : "完了にする")")
      .accessibilityValue(task.isCompleted ? "完了" : "未完了")
      .padding(.trailing, -MinutesLayout.checkTouchOverlap)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Button(action: onOpen) {
          Text(task.title)
            .font(MemoraTypography.body)
            .memoraStruck(task.isCompleted)
            .foregroundStyle(task.isCompleted ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("タスクを編集します")

        if let metadata = metadataText, !metadata.isEmpty {
          Text(metadata)
            .font(MemoraTypography.metadata)
            .foregroundStyle(overdue ? MemoraPalette.danger : MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .contentShape(Rectangle())
    .accessibilityElement(children: .contain)
  }

  private func metadata(assignee: String?, dueText: String?) -> String? {
    var parts: [String] = []
    if let assignee, !assignee.isEmpty { parts.append(assignee) }
    if let dueText, !dueText.isEmpty { parts.append(dueText) }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}
