import SwiftUI

/// Keep supporting evidence available without competing with the person's records.
struct PersonSupplementarySections: View {
  var memory: PersonMemory
  var editTask: (MemoraTask) -> Void
  var openJournal: (LifeLogEntry) -> Void

  var body: some View {
    let unresolved = memory.conversationSummary.unresolvedTopics
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      VStack(spacing: 0) {
        if !memory.assignedTasks.isEmpty {
          disclosure("担当する未完了タスク", count: memory.assignedTasks.count) {
            ForEach(memory.assignedTasks) { task in
              TaskRow(task: task, showsSource: true) { editTask(task) }
            }
          }
        }
        if !memory.sharedTasks.isEmpty {
          if !memory.assignedTasks.isEmpty { MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg) }
          disclosure("一緒の会議で残っていること", count: memory.sharedTasks.count) {
            ForEach(memory.sharedTasks) { task in
              TaskRow(task: task, showsSource: true) { editTask(task) }
            }
          }
        }
      }
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .memoraEnter()

      if !memory.nameMatchedTasks.isEmpty {
        supplementaryCard("担当名が一致するタスク（本人未確認）") {
          ForEach(memory.nameMatchedTasks) { task in
            TaskRow(task: task, showsSource: true) { editTask(task) }
          }
          Text("関連付けるには、タスクの編集で担当者を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      if !unresolved.isEmpty {
        supplementaryCard("決まっていない話題") {
          ForEach(unresolved.prefix(8)) { topic in
            NavigationLink(value: LibraryRoute.meeting(topic.id)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(topic.unresolved.joined(separator: "\n"))
                Text(topic.title).font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
              }
            }
          }
        }
      }
      if !memory.decisions.isEmpty {
        supplementaryCard("関連する会議の決定") {
          ForEach(memory.decisions, id: \.self) { decision in
            NavigationLink(value: LibraryRoute.meeting(decision.meetingID)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(decision.text)
                Text("\(decision.meetingTitle) · \(MemoraFormat.documentDate(decision.date))")
                  .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
              }
            }
          }
        }
      }
      if !memory.knowledge.isEmpty {
        supplementaryCard("参加した会議で決まったこと（\(memory.knowledge.count)）") {
          Text("参加した記録から抽出した内容です。本人が決めた・同意したとは限りません。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
          ForEach(memory.knowledge) { line in
            if let meetingID = line.meetingID {
              NavigationLink(value: LibraryRoute.meetingCitation(meetingID, line.audioStartTime ?? 0)) {
                knowledgeRow(line)
              }
            } else {
              knowledgeRow(line)
            }
          }
        }
      }
      if !memory.statements.isEmpty {
        supplementaryCard("確認できた本人の発言（\(memory.statements.count)）") {
          ForEach(memory.statements) { line in
            NavigationLink(value: LibraryRoute.meetingCitation(line.meetingID, line.start)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(line.text)
                  .font(MemoraTypography.secondary)
                  .fixedSize(horizontal: false, vertical: true)
                Text("\(line.meetingTitle) · \(MemoraFormat.documentDate(line.date))")
                  .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
              }
            }
          }
        }
      }
      if !memory.journalEntries.isEmpty {
        supplementaryCard("関連付けたジャーナル") {
          ForEach(memory.journalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("元の記録を開きます")
          }
        }
      }
      if !memory.nameMatchedJournalEntries.isEmpty {
        supplementaryCard("名前が出てくるジャーナル（本人未確認）") {
          ForEach(memory.nameMatchedJournalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("本人未確認の元の記録を開きます")
          }
          Text("関連付けるには、ジャーナルの編集で人物を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
  }

  private func disclosure<Content: View>(_ title: String, count: Int,
                                         @ViewBuilder content: @escaping () -> Content) -> some View {
    DisclosureGroup {
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        content()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .padding(.bottom, MemoraSpacing.md)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Text(title)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: MemoraSpacing.sm)
        Text("\(count)")
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textSecondary)
          .monospacedDigit()
      }
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: 52)
    }
    .tint(MemoraPalette.textSecondary)
  }

  private func supplementaryCard<Content: View>(_ title: String,
                                                @ViewBuilder content: @escaping () -> Content) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.secondary.weight(.semibold))
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        content()
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(MemoraSpacing.lg)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    }
    .memoraEnter()
  }

  private func knowledgeRow(_ line: PersonMemory.KnowledgeLine) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("\(line.kindLabel)「\(line.subject)」")
        .font(MemoraTypography.metadata)
        .foregroundStyle(MemoraPalette.textSecondary)
      Text(line.value)
        .font(MemoraTypography.secondary)
        .fixedSize(horizontal: false, vertical: true)
      if line.isProposal {
        Text("まだ確定していません")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
      } else if line.isUnresolved {
        Text("決まっていないこと")
          .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
      }
    }
  }
}
