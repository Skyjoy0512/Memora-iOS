import SwiftUI

struct TaskRow: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  var task: MemoraTask
  var showsSource = false
  /// Off where the row is read as part of a summary, so the assignee and due
  /// date do not add noise.
  var showsMetadata = true
  /// Search term to mark inside the task title.
  var highlightQuery = ""
  /// Called when the text is tapped, so the task can be edited.
  var onOpen: (() -> Void)?

  var body: some View {
    HStack(alignment: .top, spacing: MemoraSpacing.md) {
      Button {
        withAnimation(reduceMotion ? nil : .snappy) {
          model.toggleTask(task.id)
        }
        let updated = model.tasks.first { $0.id == task.id }
        InteractionFeedback.shared.send(updated?.isCompleted == !task.isCompleted ? .selection : .error)
      } label: {
        MemoraCheckCircle(isOn: task.isCompleted, size: 23)
          .contentTransition(.opacity)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("\(task.title)を\(task.isCompleted ? "未完了に戻す" : "完了にする")")
      .accessibilityValue(task.isCompleted ? "完了" : "未完了")
      .buttonStyle(.plain)
      .labelStyle(.iconOnly)
      .foregroundStyle(task.isCompleted ? AnyShapeStyle(.memoraQuiet) : AnyShapeStyle(MemoraPalette.textPrimary))

      if let onOpen {
        Button {
          InteractionFeedback.shared.send(.tap)
          onOpen()
        } label: { taskContent }
        .buttonStyle(.plain)
        .accessibilityHint("タスクを編集します")
      } else {
        taskContent
      }
    }
    .contentShape(Rectangle())
  }

  private var taskContent: some View {
    let context = showsMetadata ? TaskContextLine.text(progress: task.progress,
      workDate: task.workDate, isCompleted: task.isCompleted) : nil
    let assignee = showsMetadata ? task.assignee?.trimmingCharacters(in: .whitespacesAndNewlines) : nil
    return VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      MemoraSearchHighlight.text(task.title, query: highlightQuery)
        .font(MemoraTypography.rowTitle)
        .memoraStruck(task.isCompleted)
        .foregroundStyle(task.isCompleted ? AnyShapeStyle(.memoraQuiet) : AnyShapeStyle(MemoraPalette.textPrimary))
        .frame(maxWidth: .infinity, alignment: .leading)

      if let context {
        Text(context)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("task.context.\(task.id)")
      }

      let line = detailLine(assignee: assignee)
      if line != nil || sourceFolder != nil {
        // The folder moves to its own line before a due date is broken in two.
        ViewThatFits(in: .horizontal) {
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.xs) {
            if let line {
              line.lineLimit(1)
              if sourceFolder != nil { Text("·").accessibilityHidden(true) }
            }
            if let sourceFolder {
              MemoraFolderLabel(name: sourceFolder.name, tone: model.tone(for: sourceFolder))
            }
          }
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            if let line { line.fixedSize(horizontal: false, vertical: true) }
            if let sourceFolder {
              MemoraFolderLabel(name: sourceFolder.name, tone: model.tone(for: sourceFolder))
            }
          }
        }
        .font(MemoraTypography.metadata)
        .foregroundStyle(.memoraQuiet)
      }
      if showsMetadata, !task.isCompleted, let phrase = task.dueDatePhrase, !phrase.isEmpty {
        Text("期限の発言: \(phrase)")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .fixedSize(horizontal: false, vertical: true)
      }
      if showsMetadata, !task.isCompleted, task.dueDate == nil,
         let suggested = task.suggestedDueDate {
        Text("期限の候補: \(MemoraFormat.dueDate(suggested))")
          .font(MemoraTypography.metadata)
          .foregroundStyle(.memoraQuiet)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
    .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
    .accessibilityLabel(accessibilityLabel)
  }

  /// "自分 · 11/20(金) 期限切れ · ■ 製品" on one line, so the title stays the
  /// loudest thing in the row. Only a passed due date is coloured.
  private func detailLine(assignee: String?) -> Text? {
    var parts: [Text] = []
    if let assignee, !assignee.isEmpty { parts.append(Text(assignee)) }
    if showsMetadata, !task.isCompleted, let dueDate = task.dueDate {
      let date = MemoraFormat.dueDate(dueDate)
      parts.append(isOverdue(dueDate)
        ? Text("\(date) 期限切れ").foregroundStyle(MemoraPalette.danger)
        : Text("\(date)まで"))
    }
    if showsSource, sourceFolder == nil, let sourceTitle {
      let title = sourceTitle.trimmingCharacters(in: .whitespacesAndNewlines)
      parts.append(Text(title.isEmpty ? "無題のノート" : title))
    }
    if showsMetadata, !task.isCompleted, task.trail?.earlierDueDate != nil { parts.append(Text("会議で日が変わった")) }
    guard let first = parts.first else { return nil }
    return parts.dropFirst().reduce(first) { line, part in Text("\(line) · \(part)") }
  }

  /// The source record's title, read from the model's title map so the row does
  /// not depend on the record itself.
  private var sourceTitle: String? {
    task.meetingID.flatMap { model.meetingTitles[$0] }
  }

  /// The folder of the source record, shown with its colour in place of the
  /// record's title. VoiceOver still reads the title.
  private var sourceFolder: MemoraSpace? {
    guard showsSource, let id = task.meetingID.flatMap({ model.meeting(id: $0)?.spaceID }) else { return nil }
    return model.space(id: id)
  }

  /// Overdue once the due day has passed. A task due today is not overdue
  /// just because the time stored with its date (often midnight) went by.
  private func isOverdue(_ dueDate: Date) -> Bool {
    !task.isCompleted && dueDate < Calendar.current.startOfDay(for: .now)
  }

  /// One sentence for VoiceOver, including the state the checkbox shows.
  private var accessibilityLabel: String {
    var parts = [task.title]
    if task.isCompleted {
      parts.append("完了")
    }
    if showsMetadata {
      if !task.isCompleted { parts.append(task.progress.label) }
      if let workDate = task.workDate { parts.append("取り組む日 \(MemoraFormat.dueDate(workDate))") }
      if let assignee = task.assignee {
        parts.append("担当 \(assignee)")
      }
      if let dueDate = task.dueDate {
        if isOverdue(dueDate) {
          parts.append("期限切れ")
        }
        parts.append(MemoraFormat.dueDate(dueDate))
      }
    }
    if showsSource, let title = sourceTitle {
      parts.append("元 \(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "無題のノート" : title)")
    }
    return parts.joined(separator: "、")
  }
}
