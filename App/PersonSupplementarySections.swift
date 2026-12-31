import SwiftUI

/// Keep supporting evidence available without competing with the person's records.
struct PersonSupplementarySections: View {
  var memory: PersonMemory
  var editTask: (MemoraTask) -> Void
  var openJournal: (LifeLogEntry) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      if !memory.nameMatchedTasks.isEmpty {
        supplementaryCard("担当名が一致するタスク（本人未確認）") {
          ForEach(memory.nameMatchedTasks) { task in
            TaskRow(task: task, showsSource: true) { editTask(task) }
          }
          Text("関連付けるには、タスクの編集で担当者を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      details
      if !memory.journalEntries.isEmpty {
        supplementaryCard("関連付けたジャーナル") {
          ForEach(memory.journalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("元のノートを開きます")
          }
        }
      }
      if !memory.nameMatchedJournalEntries.isEmpty {
        supplementaryCard("名前が出てくるジャーナル（本人未確認）") {
          ForEach(memory.nameMatchedJournalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("本人未確認の元のノートを開きます")
          }
          Text("関連付けるには、ジャーナルの編集で人物を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
        }
      }
    }
  }

  /// What was decided and said in the notes, folded so the page stays short.
  @ViewBuilder
  private var details: some View {
    let hasDecisions = !memory.knowledge.isEmpty || !memory.decisions.isEmpty
    if hasDecisions || !memory.statements.isEmpty {
      VStack(spacing: 0) {
        if !memory.knowledge.isEmpty {
          disclosure("一緒のノートで決まったこと", count: memory.knowledge.count) {
            Text("ノートから取り出した内容です。本人が決めた・同意したとは限りません。")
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
        } else if !memory.decisions.isEmpty {
          disclosure("一緒のノートで決まったこと", count: memory.decisions.count) {
            ForEach(memory.decisions, id: \.self) { decision in
              NavigationLink(value: LibraryRoute.meeting(decision.meetingID)) {
                line(decision.text, source: "\(decision.meetingTitle) · \(MemoraFormat.documentDate(decision.date))")
              }
            }
          }
        }
        if !memory.statements.isEmpty {
          if hasDecisions { MemoraRowDivider().padding(.horizontal, MemoraSpacing.lg) }
          disclosure("本人の発言", count: memory.statements.count) {
            ForEach(memory.statements) { statement in
              NavigationLink(value: LibraryRoute.meetingCitation(statement.meetingID, statement.start)) {
                line(statement.text, source: "\(statement.meetingTitle) · \(MemoraFormat.documentDate(statement.date))")
              }
            }
          }
        }
      }
      .buttonStyle(.plain)
      .background(MemoraPalette.card,
                  in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
      .memoraEnter()
    }
  }

  private func line(_ text: String, source: String) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text(text)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textPrimary)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
      Text(source)
        .font(MemoraTypography.metadata).foregroundStyle(MemoraPalette.textSecondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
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
