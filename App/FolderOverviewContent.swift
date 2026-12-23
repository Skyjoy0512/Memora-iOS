import SwiftUI

/// The folder's overview. Sections are shown in a fixed order and omitted
/// wholly when empty; every row comes from the cached FolderOverview snapshot.
struct FolderOverviewContent: View {
  var overview: FolderOverview
  var isEmptyFolder: Bool
  var onCompleteTask: (UUID) -> Void
  var onOpenTasks: () -> Void
  var onOpenKnowledge: () -> Void
  var onOpenFile: (FolderOverview.File) -> Void
  var onOpenFiles: () -> Void
  var onRecord: () -> Void

  var body: some View {
    if !overview.hasContent {
      if isEmptyFolder {
        MemoraEmptyState(
          icon: ProjectWorkspaceTab.files.emptyIcon,
          title: ProjectWorkspaceTab.files.emptyTitle,
          message: ProjectWorkspaceTab.files.emptyDescription,
          actionTitle: "録音する",
          actionIcon: .waveform,
          action: onRecord
        )
        .padding(.top, MemoraSpacing.section)
        .padding(.bottom, MemoraSpacing.lg)
      }
    } else {
      VStack(alignment: .leading, spacing: MemoraSpacing.xl) {
        if let next = overview.nextMeeting {
          nextMeetingSection(next)
        }
        if !overview.remainingTasks.isEmpty {
          tasksSection
        }
        if !overview.openQuestions.isEmpty {
          knowledgeSection(title: "まだ決まっていないこと", items: overview.openQuestions)
        }
        if !overview.decisions.isEmpty {
          knowledgeSection(title: "最近決まったこと", items: overview.decisions)
        }
        if !overview.recentFiles.isEmpty {
          filesSection
        }
        if overview.showsBuildKnowledgeRow {
          KnowledgeOverviewRow(projection: nil, action: onOpenKnowledge)
        }
      }
      .padding(.top, MemoraSpacing.md)
      .padding(.bottom, MemoraSpacing.lg)
    }
  }

  private func sectionHeader(
    _ title: String,
    trailingTitle: String? = nil,
    accessibilityAction: String? = nil,
    action: (() -> Void)? = nil
  ) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityAddTraits(.isHeader)
      Spacer(minLength: MemoraSpacing.sm)
      if let trailingTitle, let action {
        Button(action: action) {
          HStack(spacing: MemoraSpacing.xxs) {
            Text(trailingTitle)
              .font(MemoraTypography.metadata.weight(.medium))
            Image(icon: .chevronRight, size: 10)
          }
          .foregroundStyle(MemoraPalette.textSecondary)
          .frame(minHeight: MemoraSpacing.touchTarget)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityAction ?? trailingTitle)
      }
    }
  }

  private func nextMeetingSection(_ meeting: FolderOverview.NextMeeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("次の会議")
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textSecondary)
        .accessibilityAddTraits(.isHeader)
      Text(MemoraFormat.meetingDate(meeting.start))
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(meeting.title)
        .font(MemoraTypography.body.weight(.medium))
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(2)
        .fixedSize(horizontal: false, vertical: true)
      Text("前回から 未完了 \(meeting.openTaskCount)件 · 未解決 \(meeting.openQuestionCount)件")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .accessibilityElement(children: .combine)
    .accessibilityIdentifier("folder.overview.nextMeeting")
  }

  private var tasksSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionHeader(
        "残っているタスク \(overview.remainingTasks.count)件",
        trailingTitle: "すべて",
        accessibilityAction: "すべてのタスクを開く",
        action: onOpenTasks
      )
      ForEach(overview.remainingTasks) { task in
        HStack(alignment: .top, spacing: MemoraSpacing.sm) {
          Button {
            InteractionFeedback.shared.send(.success)
            onCompleteTask(task.id)
          } label: {
            Image(icon: .circle, size: 22)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget,
                     alignment: .leading)
              .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityLabel("\(task.title)を完了にする")
          .accessibilityHint("このタスクを完了にします")

          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(task.title)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(2)
              .fixedSize(horizontal: false, vertical: true)
            if let metadata = taskMetadata(task) {
              Text(metadata)
                .font(MemoraTypography.metadata)
                .foregroundStyle(task.isOverdue ? MemoraPalette.danger : MemoraPalette.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.top, MemoraSpacing.md)
        }
        .accessibilityIdentifier("folder.overview.task.\(task.id.uuidString)")
      }
    }
  }

  private func knowledgeSection(title: String, items: [FolderOverview.Knowledge]) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionHeader(
        "\(title) \(items.count)件",
        trailingTitle: "すべて",
        accessibilityAction: "決定事項と未解決を開く",
        action: onOpenKnowledge
      )
      ForEach(items) { item in
        Button(action: onOpenKnowledge) {
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text(item.text)
              .font(MemoraTypography.body)
              .foregroundStyle(MemoraPalette.textPrimary)
              .lineLimit(3)
              .fixedSize(horizontal: false, vertical: true)
            if let sourceTitle = item.sourceTitle {
              Text("出どころ: \(sourceTitle)")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            }
          }
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("決定事項と未解決の画面を開きます")
        .accessibilityIdentifier("folder.overview.knowledge.\(item.id.uuidString)")
      }
    }
  }

  private var filesSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionHeader(
        "最近のファイル \(overview.recentFiles.count)件",
        trailingTitle: "すべて",
        accessibilityAction: "ファイルを開く",
        action: onOpenFiles
      )
      ForEach(overview.recentFiles) { file in
        Button { onOpenFile(file) } label: {
          HStack(alignment: .top, spacing: MemoraSpacing.md) {
            Image(icon: file.icon, size: 18)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(width: 24, height: 24)
              .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(file.title)
                .font(MemoraTypography.body.weight(.medium))
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
              Text("\(file.kindLabel) · \(MemoraFormat.shortDate(file.ref.date))")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Image(icon: .chevronRight, size: 11)
              .foregroundStyle(MemoraPalette.textSecondary)
              .padding(.top, MemoraSpacing.xs)
              .accessibilityHidden(true)
          }
          .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("開きます")
        .accessibilityIdentifier("folder.overview.file.\(file.id)")
      }
    }
  }

  private func taskMetadata(_ task: FolderOverview.Task) -> String? {
    var parts: [String] = []
    if let assignee = task.assignee, !assignee.isEmpty { parts.append(assignee) }
    if let dueDate = task.dueDate {
      let date = dueDate.formatted(.dateTime.month().day().locale(Locale(identifier: "ja_JP")))
      parts.append(task.isOverdue ? "期限切れ \(date)" : "期限 \(date)")
    }
    return parts.isEmpty ? nil : parts.joined(separator: " · ")
  }
}
