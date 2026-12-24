import SwiftUI

/// The folder's overview. Sections are shown in a fixed order and omitted
/// wholly when empty; every row comes from the cached FolderOverview snapshot.
struct FolderOverviewContent: View {
  var overview: FolderOverview
  var isEmptyFolder: Bool
  var onCompleteTask: (UUID) -> Void
  var onOpenTasks: () -> Void
  var onOpenKnowledge: () -> Void
  var onOpenSubfolder: (UUID) -> Void
  var onOpenFile: (FolderOverview.File) -> Void
  var onOpenFiles: () -> Void
  var onRecord: () -> Void

  @Environment(\.dynamicTypeSize) private var typeSize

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
          knowledgeSection(title: "まだ決まっていないこと",
                           detail: "\(overview.openQuestionCount)件",
                           items: overview.openQuestions)
        }
        if !overview.decisions.isEmpty {
          knowledgeSection(title: "最近決まったこと",
                           detail: "\(overview.decisionCount)件",
                           items: overview.decisions)
        }
        if !overview.subfolders.isEmpty {
          subfoldersSection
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

  @ViewBuilder
  private func sectionHeader(
    _ title: String,
    detail: String? = nil,
    trailingTitle: String? = nil,
    accessibilityAction: String? = nil,
    action: (() -> Void)? = nil
  ) -> some View {
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        sectionTitle(title, detail: detail)
        if let trailingTitle, let action {
          HStack(spacing: 0) {
            Spacer(minLength: 0)
            sectionAction(trailingTitle, accessibilityAction: accessibilityAction, action: action)
          }
        }
      }
    } else {
      HStack(alignment: .center, spacing: MemoraSpacing.sm) {
        sectionTitle(title, detail: detail)
        Spacer(minLength: MemoraSpacing.sm)
      }
      .frame(minHeight: 28)
      .overlay(alignment: .trailing) {
        if let trailingTitle, let action {
          sectionAction(trailingTitle, accessibilityAction: accessibilityAction, action: action)
        }
      }
    }
  }

  private func sectionTitle(_ title: String, detail: String?) -> some View {
    Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          sectionTitleText(title)
          if let detail {
            sectionDetailText(detail)
          }
        }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          sectionTitleText(title)
          if let detail {
            sectionDetailText(detail)
          }
        }
      }
    }
    .fixedSize(horizontal: false, vertical: true)
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isHeader)
  }

  private func sectionTitleText(_ title: String) -> some View {
    Text(title)
      .font(MemoraTypography.body.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
  }

  private func sectionDetailText(_ detail: String) -> some View {
    Text(detail)
      .font(MemoraTypography.metadata)
      .foregroundStyle(MemoraPalette.textSecondary)
  }

  private func sectionAction(
    _ title: String,
    accessibilityAction: String?,
    action: @escaping () -> Void
  ) -> some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.xxs) {
        Text(title)
          .font(MemoraTypography.metadata.weight(.medium))
        Image(icon: .chevronRight, size: 10)
      }
      .foregroundStyle(MemoraPalette.textSecondary)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(accessibilityAction ?? title)
  }

  private func nextMeetingSection(_ meeting: FolderOverview.NextMeeting) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("次の会議")
        .font(MemoraTypography.body.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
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
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        "残っているタスク",
        detail: "\(overview.remainingTaskCount)件",
        trailingTitle: "すべて",
        accessibilityAction: "すべてのタスクを開く",
        action: onOpenTasks
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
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
  }

  private func knowledgeSection(
    title: String,
    detail: String,
    items: [FolderOverview.Knowledge]
  ) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        title,
        detail: detail,
        trailingTitle: "すべて",
        accessibilityAction: "決定事項と未解決を開く",
        action: onOpenKnowledge
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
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
  }

  private var subfoldersSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        "サブフォルダ",
        trailingTitle: "すべて",
        accessibilityAction: "すべてのサブフォルダを開く",
        action: onOpenFiles
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(overview.subfolders) { folder in
          Button { onOpenSubfolder(folder.id) } label: {
            HStack(alignment: .center, spacing: MemoraSpacing.md) {
              FolderIconTile(symbol: folder.symbol, tileSize: 32, iconSize: 17)
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(folder.name)
                  .font(MemoraTypography.body.weight(.medium))
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                  .fixedSize(horizontal: false, vertical: true)
                Text(folder.countSummary)
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
                  .fixedSize(horizontal: false, vertical: true)
              }
              .frame(maxWidth: .infinity, alignment: .leading)
              Image(icon: .chevronRight, size: 11)
                .foregroundStyle(MemoraPalette.textSecondary)
                .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityElement(children: .combine)
          .accessibilityHint("フォルダを開きます")
          .accessibilityIdentifier("folder.overview.subfolder.\(folder.id.uuidString)")
        }
      }
    }
  }

  private var filesSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        "最近のファイル",
        trailingTitle: "すべて",
        accessibilityAction: "ファイルを開く",
        action: onOpenFiles
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(overview.recentFiles) { file in
          Button { onOpenFile(file) } label: {
            HStack(alignment: .top, spacing: MemoraSpacing.md) {
              Group {
                if let thumbnail = file.sourceThumbnail {
                  ProjectSourceThumbnail(
                    thumbnailReference: thumbnail.reference,
                    icon: thumbnail.icon,
                    serviceAssetName: thumbnail.serviceAssetName,
                    size: 24,
                    iconSize: 17)
                } else {
                  Image(icon: file.icon, size: 18)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .frame(width: 24, height: 24)
                }
              }
              .padding(.top, 3)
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
