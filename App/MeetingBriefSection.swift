import SwiftUI

/// "前回から": what earlier meetings of this series left open — unfinished
/// tasks, undecided points and what was decided — so the next one can start
/// where the last ended.
struct MeetingBriefSection: View {
  var brief: MeetingBrief
  var onOpenRecord: (UUID) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Label("前回から", icon: .clockArrowCirclepath)
        .font(MemoraTypography.rowTitle)

      Button {
        onOpenRecord(brief.lastMeeting.id)
      } label: {
        HStack(alignment: .top, spacing: 12) {
          VStack(alignment: .leading, spacing: 4) {
            Text(brief.lastMeeting.displayTitle)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(.primary)
              .lineLimit(2)
            Text(lastMeetingCaption)
              .font(MemoraTypography.metadata)
              .foregroundStyle(.secondary)
            if !brief.lastMeeting.summary.isEmpty {
              Text(brief.lastMeeting.shortSummaryPreview)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
          }
          Spacer(minLength: 8)
          Image(icon: .chevronRight, size: 13)
            .foregroundStyle(.tertiary)
        }
        .padding(MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraCard()
        .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      }
      .buttonStyle(.plain)
      .accessibilityHint("前回の記録を開きます")

      if brief.isEmpty {
        MemoraEmptyNote("前回の記録に、残っているタスクや未決事項はありません")
      }

      if !brief.openTasks.isEmpty {
        group("未完了のタスク", count: brief.openTasks.count) {
          ForEach(brief.openTasks) { task in
            bullet(taskLine(task))
          }
        }
      }

      if !brief.openQuestions.isEmpty {
        group("まだ決まっていないこと", count: brief.openQuestions.count) {
          ForEach(brief.openQuestions.indices, id: \.self) { index in
            bullet(brief.openQuestions[index])
          }
        }
      }

      if !brief.decisions.isEmpty {
        group("前回決まったこと", count: brief.decisions.count) {
          ForEach(brief.decisions.indices, id: \.self) { index in
            bullet(brief.decisions[index])
          }
        }
      }

      // Knowledge adds the cross-meeting state, without repeating the last
      // meeting's own lines.
      let known = Set(brief.decisions + brief.openQuestions)
      let decisions = brief.currentDecisions.filter { !known.contains($0) }
      if !decisions.isEmpty {
        group("いま有効な決定", count: decisions.count) {
          ForEach(decisions.indices, id: \.self) { index in
            bullet(decisions[index])
          }
        }
      }
      let questions = brief.currentOpenQuestions.filter { !known.contains($0) }
      if !questions.isEmpty {
        group("まだ開いていること", count: questions.count) {
          ForEach(questions.indices, id: \.self) { index in
            bullet(questions[index])
          }
        }
      }

      if !brief.recentChanges.isEmpty {
        VStack(alignment: .leading, spacing: 8) {
          Text("前回からの変化 \(brief.recentChanges.count)")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
          ForEach(brief.recentChanges.indices, id: \.self) { index in
            let change = brief.recentChanges[index]
            VStack(alignment: .leading, spacing: 2) {
              if change.subject != change.value {
                Text(change.subject)
                  .font(.footnote.weight(.medium))
              }
              Text(change.value)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
              if let previous = change.previousValue, !previous.isEmpty {
                Text("以前：\(previous)")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(.secondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
              if let reason = change.reason, !reason.isEmpty {
                Text("理由：\(reason)")
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(.secondary)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
        .accessibilityElement(children: .contain)
      }
    }
  }

  private var lastMeetingCaption: String {
    let date = MemoraFormat.meetingDate(brief.lastMeeting.createdAt)
    return brief.recordCount > 1 ? "\(date) · これまで\(brief.recordCount)回" : date
  }

  private func taskLine(_ task: MemoraTask) -> String {
    var details: [String] = []
    if let assignee = task.assignee, !assignee.isEmpty { details.append(assignee) }
    if let due = task.dueDate { details.append(due.formatted(.dateTime.month().day())) }
    return details.isEmpty ? task.title : "\(task.title)（\(details.joined(separator: "・"))）"
  }

  private func group(_ title: String, count: Int, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      Text("\(title) \(count)")
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.secondary)
      content()
    }
    .accessibilityElement(children: .contain)
  }

  private func bullet(_ text: String) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
      Text("•")
        .foregroundStyle(.secondary)
      Text(InlineMarkdownEditor.attributed(text))
        .font(.subheadline)
        .lineSpacing(3)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
