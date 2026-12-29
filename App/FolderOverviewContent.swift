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

  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    if !overview.hasContent {
      if isEmptyFolder {
        MemoraEmptyState(
          illustration: .folder,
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
                           items: overview.openQuestions,
                           accessibilityAction: "決定事項と決まっていないことを開く")
        }
        if !overview.decisions.isEmpty {
          knowledgeSection(title: "最近決まったこと",
                           detail: "\(overview.decisionCount)件",
                           items: overview.decisions,
                           accessibilityAction: "決定事項と決まっていないことを開く")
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
      .padding(.top, MemoraSpacing.sm)
      .padding(.bottom, MemoraSpacing.lg)
    }
  }

  @ViewBuilder
  private func sectionHeader(
    _ title: String,
    detail: String? = nil,
    trailingTitle: String? = nil,
    accessibilityAction: String? = nil,
    action: (() -> Void)? = nil,
    rowAction: (() -> Void)? = nil
  ) -> some View {
    let base = Group {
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
        HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
          sectionTitle(title, detail: detail)
          Spacer(minLength: MemoraSpacing.sm)
          if let trailingTitle, let action {
            sectionAction(trailingTitle, accessibilityAction: accessibilityAction, action: action)
          }
        }
      }
    }
    .memoraEnter()
    if let rowAction {
      base
        .contentShape(Rectangle())
        .onTapGesture(perform: rowAction)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: Text(accessibilityAction ?? title)) { action?() }
    } else if let accessibilityAction, let action, trailingTitle == nil {
      base.accessibilityAction(named: Text(accessibilityAction)) { action() }
    } else {
      base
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
      .font(MemoraTypography.sectionHeading)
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
      Text(title)
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
        .frame(minHeight: MemoraSpacing.touchTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(accessibilityAction ?? title)
  }

  private func nextMeetingSection(_ meeting: FolderOverview.NextMeeting) -> some View {
    let parts = monthDay(meeting.start)
    return HStack(spacing: MemoraSpacing.md) {
      VStack(spacing: 0) {
        Text(parts.month)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.danger)
        Text(parts.day)
          .font(MemoraTypography.sectionHeading)
          .foregroundStyle(MemoraPalette.textPrimary)
          .monospacedDigit()
      }
      .frame(width: 44, height: 48)
      .background(MemoraPalette.calendarTile,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.field, style: .continuous))
      .accessibilityHidden(true)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text("次の会議")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(meeting.title)
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Text(MemoraFormat.meetingTime(meeting.start))
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .monospacedDigit()
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .padding(.vertical, MemoraSpacing.md)
    .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
    .background(MemoraPalette.card,
                in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("次の会議、\(parts.month) \(parts.day)、\(meeting.title)、\(MemoraFormat.meetingTime(meeting.start))")
    .accessibilityValue("前回から 未完了 \(meeting.openTaskCount)件 · 決まっていないこと \(meeting.openQuestionCount)件")
    .accessibilityIdentifier("folder.overview.nextMeeting")
    .memoraEnter()
  }

  private func monthDay(_ date: Date) -> (month: String, day: String) {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.dateFormat = "MMM"
    let month = formatter.string(from: date).uppercased()
    let day = String(Calendar(identifier: .gregorian).component(.day, from: date))
    return (month, day)
  }

  private var tasksSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        "残っているタスク",
        detail: "\(overview.remainingTaskCount)件",
        accessibilityAction: "すべてのタスクを開く",
        action: onOpenTasks,
        rowAction: onOpenTasks
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(overview.remainingTasks) { task in
          HStack(alignment: .top, spacing: 0) {
            Button {
              InteractionFeedback.shared.send(.success)
              onCompleteTask(task.id)
            } label: {
              Image(icon: .circle, size: 22)
                .foregroundStyle(MemoraPalette.textPrimary)
                .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget,
                       alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, -MinutesLayout.checkTouchOverlap)
            .accessibilityLabel("\(task.title)を完了にする")
            .accessibilityHint("このタスクを完了にします")

            VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
              Text(task.title)
                .font(MemoraTypography.body)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
              if let metadata = taskMetadata(task) {
                metadata
                  .font(MemoraTypography.metadata)
                  .foregroundStyle(MemoraPalette.textSecondary)
                  .lineLimit(2)
                  .fixedSize(horizontal: false, vertical: true)
              }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, MemoraSpacing.sm)
          }
          .frame(minHeight: MemoraSpacing.rowMinHeight, alignment: .top)
          .accessibilityIdentifier("folder.overview.task.\(task.id.uuidString)")
          .memoraEnter()
        }
      }
    }
    .memoraEnter()
  }

  private func knowledgeSection(
    title: String,
    detail: String,
    items: [FolderOverview.Knowledge],
    accessibilityAction: String
  ) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      sectionHeader(
        title,
        detail: detail,
        accessibilityAction: accessibilityAction,
        action: onOpenKnowledge
      )
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        ForEach(items) { item in
          Button(action: onOpenKnowledge) {
            HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
              Text("·")
                .font(MemoraTypography.readingBody)
                .foregroundStyle(MemoraPalette.textSecondary)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(item.text)
                  .font(MemoraTypography.readingBody)
                  .foregroundStyle(MemoraPalette.textPrimary)
                  .lineLimit(3)
                  .multilineTextAlignment(.leading)
                  .fixedSize(horizontal: false, vertical: true)
                if let sourceTitle = item.sourceTitle {
                  Text("出どころ: \(sourceTitle)")
                    .font(MemoraTypography.metadata)
                    .foregroundStyle(MemoraPalette.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                }
              }
              .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowMinHeight, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(.plain)
          .accessibilityElement(children: .combine)
          .accessibilityHint("決定事項と決まっていないことの画面を開きます")
          .accessibilityIdentifier("folder.overview.knowledge.\(item.id.uuidString)")
          .memoraEnter()
        }
      }
    }
  }

  private var subfoldersSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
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
              FolderIconTile(symbol: folder.symbol, tileSize: 40, iconSize: 24,
                             tone: model.tone(forFolder: folder.id))
                .accessibilityHidden(true)
              VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
                Text(folder.name)
                  .font(MemoraTypography.rowTitle)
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
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityElement(children: .combine)
          .accessibilityHint("フォルダを開きます")
          .accessibilityIdentifier("folder.overview.subfolder.\(folder.id.uuidString)")
          .memoraEnter()
        }
      }
    }
    .memoraEnter()
  }

  private var filesSection: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      sectionHeader(
        "最近のファイル",
        trailingTitle: "すべて",
        accessibilityAction: "ファイルを開く",
        action: onOpenFiles
      )
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(overview.recentFiles.enumerated()), id: \.element.id) { index, file in
          Button { onOpenFile(file) } label: {
            VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
              Text(file.title)
                .font(MemoraTypography.rowTitle)
                .foregroundStyle(MemoraPalette.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
              Text(file.detailLabel ?? "\(file.kindLabel) · \(MemoraFormat.shortDate(file.ref.date))")
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowDetailedHeight, alignment: .leading)
            .contentShape(Rectangle())
          }
          .buttonStyle(MemoraRowButtonStyle())
          .accessibilityElement(children: .combine)
          .accessibilityHint("開きます")
          .accessibilityIdentifier("folder.overview.file.\(file.id)")
          .memoraEnter()
          if index < overview.recentFiles.count - 1 {
            MemoraRowDivider()
          }
        }
      }
    }
    .memoraEnter()
  }

  /// The same line as `TaskRow`: only a passed due date is coloured.
  private func taskMetadata(_ task: FolderOverview.Task) -> Text? {
    var parts: [Text] = []
    if let assignee = task.assignee, !assignee.isEmpty { parts.append(Text(assignee)) }
    if let dueDate = task.dueDate {
      let date = MemoraFormat.dueDate(dueDate)
      parts.append(task.isOverdue
        ? Text("\(date) 期限切れ").foregroundStyle(MemoraPalette.danger)
        : Text("\(date)まで"))
    }
    guard let first = parts.first else { return nil }
    return parts.dropFirst().reduce(first) { line, part in Text("\(line) · \(part)") }
  }
}
