import Foundation

@main
struct FolderOverviewChecks {
  static func main() {
    checkTasks()
    checkKnowledge()
    checkContentFlags()
    print("FolderOverviewChecks: passed (overdue-first task order, limit and pre-limit totals, completed/unrelated exclusion; current decisions and open questions exclude proposals/rejected/superseded with pre-limit totals; source titles, section limits, subfolder-only content and empty/build-row state; local fixture)")
  }

  static func checkTasks() {
    let folderMeeting = UUID(), childMeeting = UUID(), otherMeeting = UUID()
    let today = Date(timeIntervalSince1970: 1_800_000_000)
    let boundary = Calendar(identifier: .gregorian).startOfDay(for: today)
    let taskA = MemoraTask(id: UUID(), title: "期限なし", meetingID: folderMeeting, isCompleted: false)
    let taskB = MemoraTask(id: UUID(), title: "今日", meetingID: folderMeeting,
                           dueDate: boundary.addingTimeInterval(3600), isCompleted: false)
    let taskC = MemoraTask(id: UUID(), title: "期限切れ", meetingID: childMeeting,
                           dueDate: boundary.addingTimeInterval(-3600), isCompleted: false)
    let taskD = MemoraTask(id: UUID(), title: "完了済み", meetingID: folderMeeting,
                           dueDate: boundary.addingTimeInterval(-7200), isCompleted: true)
    let taskE = MemoraTask(id: UUID(), title: "別フォルダ", meetingID: otherMeeting,
                           dueDate: boundary.addingTimeInterval(-7200), isCompleted: false)
    let taskF = MemoraTask(id: UUID(), title: "全体", meetingID: nil,
                           dueDate: boundary.addingTimeInterval(-7200), isCompleted: false)
    let taskG = MemoraTask(id: UUID(), title: "来週", meetingID: folderMeeting, assignee: "佐藤",
                           dueDate: boundary.addingTimeInterval(7 * 86_400), isCompleted: false)
    let ids: Set<UUID> = [folderMeeting, childMeeting]
    let selected = FolderOverview.tasks(
      from: [taskA, taskB, taskC, taskD, taskE, taskF, taskG],
      recordIDs: ids, startOfToday: boundary)
    precondition(selected.count == FolderOverview.sectionLimit)
    precondition(selected.map(\.title) == ["期限切れ", "今日", "来週"])
    precondition(selected[0].isOverdue && !selected[1].isOverdue && !selected[2].isOverdue)
    precondition(selected[2].assignee == "佐藤")
    let all = FolderOverview.tasks(
      from: [taskA, taskB, taskC, taskD, taskE, taskF, taskG],
      recordIDs: ids, startOfToday: boundary, limit: 10)
    precondition(all.count == 4 && !all.contains { $0.title == "完了済み" || $0.title == "別フォルダ" || $0.title == "全体" })
    precondition(all.last?.title == "期限なし" && all.last?.dueDate == nil)
    precondition(FolderOverview.tasks(from: [taskE, taskF], recordIDs: ids, startOfToday: boundary).isEmpty)
    let taskSection = FolderOverview.taskSection(
      from: [taskA, taskB, taskC, taskD, taskE, taskF, taskG],
      recordIDs: ids, startOfToday: boundary, limit: 2)
    precondition(taskSection.items.count == 2 && taskSection.total == 4)
  }

  static func checkKnowledge() {
    let sourceA = UUID(), sourceB = UUID(), sourceMissing = UUID()
    let base = Date(timeIntervalSince1970: 1_800_000_000)
    func item(_ id: UUID? = nil, kind: KnowledgeKind, status: KnowledgeStatus, value: String,
              date: Date, review: KnowledgeReviewState = .unreviewed,
              sources: [UUID]) -> KnowledgeItem {
      KnowledgeItem(id: id ?? UUID(), kind: kind, subject: value, currentValue: value,
                    status: status, reviewState: review, origin: .summaryExtraction,
                    effectiveAt: date, evidenceIDs: [UUID()], sourceIDs: sources)
    }
    let decisionOld = item(kind: .decision, status: .active, value: "古い決定", date: base, sources: [sourceA])
    let decisionNew = item(kind: .commitment, status: .active, value: "新しい決定", date: base.addingTimeInterval(60), sources: [sourceB, sourceA, sourceB])
    let proposal = item(kind: .decision, status: .proposed, value: "提案", date: base.addingTimeInterval(120), sources: [sourceA])
    let rejected = item(kind: .decision, status: .active, value: "却下", date: base.addingTimeInterval(180), review: .rejected, sources: [sourceA])
    let superseded = item(kind: .decision, status: .superseded, value: "廃止", date: base.addingTimeInterval(240), sources: [sourceA])
    let questionOld = item(kind: .openQuestion, status: .unresolved, value: "質問1", date: base, sources: [sourceMissing, sourceA])
    let questionNew = item(kind: .openQuestion, status: .unresolved, value: "質問2", date: base.addingTimeInterval(30), sources: [sourceB])
    let resolved = item(kind: .openQuestion, status: .resolved, value: "解決済み", date: base.addingTimeInterval(90), sources: [sourceA])
    let disputedQuestion = item(kind: .openQuestion, status: .disputed, value: "要確認", date: base.addingTimeInterval(100), sources: [sourceA])
    let items = [decisionOld, decisionNew, proposal, rejected, superseded,
                 questionOld, questionNew, resolved, disputedQuestion]
    let titles = [sourceA: "会議A", sourceB: "会議B"]
    let decisions = FolderOverview.knowledge(from: items, sourceTitles: titles, kind: .decision)
    precondition(decisions.map(\.text) == ["新しい決定", "古い決定"])
    precondition(decisions[0].sourceTitle == "会議B・会議A")
    let questions = FolderOverview.knowledge(from: items, sourceTitles: titles, kind: .openQuestion)
    precondition(questions.map(\.text) == ["質問2", "質問1"])
    precondition(questions[1].sourceTitle == "会議A")
    let limited = FolderOverview.knowledge(from: items, sourceTitles: titles, kind: .openQuestion, limit: 1)
    precondition(limited.map(\.text) == ["質問2"])
    let knowledgeSection = FolderOverview.knowledgeSection(
      from: items, sourceTitles: titles, kind: .decision, limit: 1)
    precondition(knowledgeSection.items.map(\.text) == ["新しい決定"]
      && knowledgeSection.total == 2)
    let unknown = FolderOverview.knowledge(from: items, sourceTitles: [:], kind: .decision)
    precondition(unknown.allSatisfy { $0.sourceTitle == nil })
  }

  static func checkContentFlags() {
    var overview = FolderOverview()
    precondition(!overview.hasContent)
    overview.showsBuildKnowledgeRow = true
    precondition(overview.hasContent)
    var empty = FolderOverview()
    empty.recentFiles = [FolderOverview.File(
      ref: LibraryEntryRef(kind: .meeting, id: UUID(), date: Date(timeIntervalSince1970: 1)),
      title: "記録", kindLabel: "議事録", icon: .docText)]
    precondition(empty.hasContent)
    var onlySubfolder = FolderOverview()
    onlySubfolder.subfolders = [FolderOverview.Subfolder(
      id: UUID(), name: "子フォルダ", symbol: "folder.folder", countSummary: "空のフォルダ")]
    precondition(onlySubfolder.hasContent)
  }
}
