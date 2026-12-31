import SwiftUI

/// One next step in the summary and source lists: circle, title, then the
/// assignee and due date on the line beneath.
struct MeetingTaskSummaryRow: View {
  var task: MemoraTask
  /// Someone else's homework is marked with their face instead of a circle.
  var owner: String? = nil
  var ownerPhoto: Data? = nil
  @Environment(\.dynamicTypeSize) private var typeSize
  var onToggle: () -> Void
  var onOpen: () -> Void

  var body: some View {
    let assignee = task.assignee?.trimmingCharacters(in: .whitespacesAndNewlines)
    let dueText = task.dueDate.map { MinutesDateFormat.shortDate($0) }
    // The day stands alone on the right, unless the text is too large to share a line.
    let showsDueBeside = !typeSize.isAccessibilitySize && dueText != nil
    let metadataText = metadata(assignee: assignee, dueText: showsDueBeside ? nil : dueText)
    let overdue = task.isCompleted == false && (task.dueDate.map { $0 < Calendar.current.startOfDay(for: .now) } ?? false)
    HStack(alignment: metadataText == nil ? .center : .top, spacing: 0) {
      Button(action: onToggle) {
        Group {
          if let owner, !task.isCompleted {
            PersonAvatar(name: owner, size: 28, photoData: ownerPhoto)
          } else {
            MemoraCheckCircle(isOn: task.isCompleted, size: MinutesLayout.checkCircle)
              .foregroundStyle(task.isCompleted ? MemoraPalette.textSecondary : MemoraPalette.textPrimary)
          }
        }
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
            .foregroundStyle(overdue && !showsDueBeside ? MemoraPalette.danger : MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      if showsDueBeside, let dueText {
        Text(dueText)
          .font(MemoraTypography.secondary)
          .monospacedDigit()
          .foregroundStyle(overdue ? MemoraPalette.danger : MemoraPalette.textPrimary)
          .padding(.leading, MemoraSpacing.md)
      }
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
