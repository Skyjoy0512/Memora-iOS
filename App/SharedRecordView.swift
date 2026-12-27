import SwiftUI

/// A teammate's shared record, read-only. It is drawn like a record of one's
/// own, but says whose it is and that it cannot be edited here.
struct SharedRecordView: View {
  @Environment(MemoraModel.self) private var model
  var recordID: String

  var body: some View {
    if let record = model.cloudSharing.sharedRecord(id: recordID) {
      let meeting = record.meeting

      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.xl) {
          header(record)

          CollapsibleInsightSection(.summary, showsDivider: false) {
            if meeting.summary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
              MemoraEmptyNote("要約はありません")
            } else if MarkdownBlockParser.hasBlockStructure(meeting.summary) {
              MarkdownDocumentView(markdown: meeting.summary, isLazy: true)
                .textSelection(.enabled)
            } else {
              Text(InlineMarkdownEditor.attributed(meeting.summary))
                .memoraReadingText()
                .textSelection(.enabled)
            }
          }

          CollapsibleInsightSection(.decisions) {
            bullets(meeting.decisions, empty: "明確な決定はありません")
          }

          CollapsibleInsightSection(.tasks) {
            if record.tasks.isEmpty {
              MemoraEmptyNote("タスクはありません")
            } else {
              VStack(alignment: .leading, spacing: MemoraSpacing.md) {
                ForEach(record.tasks) { task in
                  taskRow(task)
                }
              }
            }
          }

          CollapsibleInsightSection(.openQuestions) {
            bullets(meeting.openQuestions, empty: "決まっていないことはありません")
          }

          CollapsibleInsightSection(.keyPoints) {
            bullets(meeting.keyPoints, empty: "ポイントはありません")
          }

          if !meeting.transcript.isEmpty {
            transcript(meeting)
          }
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.bottom, MemoraSpacing.section)
        .frame(maxWidth: .infinity, alignment: .center)
      }
      .navigationTitle("共有された記録")
      .navigationBarTitleDisplayMode(.inline)
      .memoraBackButton()
    } else {
      MemoraEmptyState(
        illustration: .search,
        title: "共有が見つかりません",
        message: "共有が停止されたか、まだ読み込まれていません。"
      )
    }
  }

  private func header(_ record: SharedRecord) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      SharedOwnerBadge(ownerName: record.ownerName)

      Text(record.meeting.displayTitle)
        .font(MemoraTypography.screenTitle)

      Text(([MemoraFormat.meetingDate(record.meeting.createdAt),
        MemoraFormat.duration(record.meeting.duration)] + (record.projectName.map { [$0] } ?? []))
        .joined(separator: " · "))
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)

      Label("閲覧のみ", icon: .lock)
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
    .padding(.top, MemoraSpacing.sm)
  }

  @ViewBuilder
  private func bullets(_ items: [String], empty: String) -> some View {
    if items.isEmpty {
      Text(empty)
        .font(.subheadline)
        .foregroundStyle(.secondary)
    } else {
      VStack(alignment: .leading, spacing: 8) {
        ForEach(items.indices, id: \.self) { index in
          HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
            Circle()
              .fill(Color.primary)
              .frame(width: 5, height: 5)
            Text(InlineMarkdownEditor.attributed(items[index]))
              .frame(maxWidth: .infinity, alignment: .leading)
          }
        }
      }
      .textSelection(.enabled)
    }
  }

  private func taskRow(_ task: MemoraTask) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.md) {
      MemoraCheckCircle(isOn: task.isCompleted)
        .foregroundStyle(task.isCompleted ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
      VStack(alignment: .leading, spacing: 2) {
        Text(task.title)
          .memoraStruck(task.isCompleted)
        if let assignee = task.assignee, !assignee.isEmpty {
          Text(assignee)
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
        }
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityValue(task.isCompleted ? "完了" : "未完了")
  }

  private func transcript(_ meeting: Meeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      Divider()
        .padding(.bottom, MemoraSpacing.sm)
      Label("文字起こし", icon: .textBubble)
        .font(MemoraTypography.sectionHeading.bold())

      LazyVStack(alignment: .leading, spacing: 16) {
        ForEach(meeting.transcript) { segment in
          VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
              Text(MemoraFormat.duration(segment.timestamp))
                .monospacedDigit()
              if meeting.hasSpeakerSeparation {
                Text(segment.speaker)
                  .fontWeight(.semibold)
              }
            }
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            Text(segment.text)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      .textSelection(.enabled)
    }
  }
}
