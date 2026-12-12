import SwiftUI

/// Keep supporting evidence available without competing with the person's records.
struct PersonSupplementarySections: View {
  var memory: PersonMemory
  var editTask: (MemoraTask) -> Void
  var openJournal: (LifeLogEntry) -> Void

  var body: some View {
    let unresolved = memory.conversationSummary.unresolvedTopics

    if !unresolved.isEmpty {
      Section {
        DisclosureGroup("未解決の話題") {
          ForEach(unresolved.prefix(8)) { topic in
            NavigationLink(value: LibraryRoute.meeting(topic.id)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(topic.unresolved.joined(separator: "\n"))
                Text(topic.title).font(MemoraTypography.metadata).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
    if !memory.assignedTasks.isEmpty {
      Section {
        DisclosureGroup("担当する未完了タスク（\(memory.assignedTasks.count)）") {
          ForEach(memory.assignedTasks) { task in
            TaskRow(task: task, showsSource: true) { editTask(task) }
          }
        }
      }
    }
    if !memory.nameMatchedTasks.isEmpty {
      Section {
        DisclosureGroup("担当名が一致するタスク（本人未確認）") {
          ForEach(memory.nameMatchedTasks) { task in
            TaskRow(task: task, showsSource: true) { editTask(task) }
          }
          Text("関連付けるには、タスクの編集で担当者を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(.secondary)
        }
      }
    }
    if !memory.sharedTasks.isEmpty {
      Section {
        DisclosureGroup("一緒の会議で残っていること") {
          ForEach(memory.sharedTasks) { task in
            TaskRow(task: task, showsSource: true) { editTask(task) }
          }
        }
      }
    }
    if !memory.decisions.isEmpty {
      Section {
        DisclosureGroup("関連する会議の決定") {
          ForEach(memory.decisions, id: \.self) { decision in
            NavigationLink(value: LibraryRoute.meeting(decision.meetingID)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(decision.text)
                Text("\(decision.meetingTitle) · \(MemoraFormat.documentDate(decision.date))")
                  .font(MemoraTypography.metadata).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
    if !memory.knowledge.isEmpty {
      Section {
        DisclosureGroup("参加した会議で決まったこと（\(memory.knowledge.count)）") {
          Text("参加した記録から抽出した内容です。本人が決めた・同意したとは限りません。")
            .font(MemoraTypography.metadata).foregroundStyle(.secondary)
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
    }
    if !memory.statements.isEmpty {
      Section {
        DisclosureGroup("確認できた本人の発言（\(memory.statements.count)）") {
          ForEach(memory.statements) { line in
            NavigationLink(value: LibraryRoute.meetingCitation(line.meetingID, line.start)) {
              VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
                Text(line.text)
                  .font(MemoraTypography.secondary)
                  .fixedSize(horizontal: false, vertical: true)
                Text("\(line.meetingTitle) · \(MemoraFormat.documentDate(line.date))")
                  .font(MemoraTypography.metadata).foregroundStyle(.secondary)
              }
            }
          }
        }
      }
    }
    if !memory.journalEntries.isEmpty {
      Section {
        DisclosureGroup("関連付けたジャーナル") {
          ForEach(memory.journalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("元の記録を開きます")
          }
        }
      }
    }
    if !memory.nameMatchedJournalEntries.isEmpty {
      Section {
        DisclosureGroup("名前が出てくるジャーナル（本人未確認）") {
          ForEach(memory.nameMatchedJournalEntries) { entry in
            Button { openJournal(entry) } label: { LifeLogRow(entry: entry) }
              .buttonStyle(.plain)
              .accessibilityElement(children: .combine)
              .accessibilityHint("本人未確認の元の記録を開きます")
          }
          Text("関連付けるには、ジャーナルの編集で人物を選んでください。")
            .font(MemoraTypography.metadata).foregroundStyle(.secondary)
        }
      }
    }
  }

  private func knowledgeRow(_ line: PersonMemory.KnowledgeLine) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Text("\(line.kind.label)「\(line.subject)」")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
      Text(line.value)
        .font(MemoraTypography.secondary)
        .fixedSize(horizontal: false, vertical: true)
      if line.status == .proposed {
        Text("まだ確定していません")
          .font(MemoraTypography.metadata).foregroundStyle(.secondary)
      } else if line.status == .unresolved {
        Text("未解決")
          .font(MemoraTypography.metadata).foregroundStyle(.secondary)
      }
    }
  }
}
