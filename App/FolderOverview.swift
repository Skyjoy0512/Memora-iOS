import Foundation

/// The folder's "概要" content, computed once from a data revision and read
/// without scanning the model collections in the view body.
struct FolderOverview: Equatable, Sendable {
  struct NextMeeting: Equatable, Sendable {
    var eventID: String
    var title: String
    var start: Date
    var openTaskCount: Int
    var openQuestionCount: Int
  }

  struct Task: Identifiable, Equatable, Sendable {
    var id: UUID
    var title: String
    var assignee: String?
    var dueDate: Date?
    var isOverdue: Bool
  }

  struct Knowledge: Identifiable, Equatable, Sendable {
    var id: UUID
    var text: String
    var sourceTitle: String?
  }

  struct File: Identifiable, Equatable, Sendable {
    var ref: LibraryEntryRef
    var title: String
    var kindLabel: String
    var icon: MemoraIcon
    var id: String { ref.sortID }
  }

  struct CacheKey: Equatable {
    var folderID: UUID
    var collectionRevision: Int
    var tasksRevision: Int
    var knowledgeRevision: Int
    var knowledgeItemCount: Int
    var knowledgeEvidenceCount: Int
    var knowledgeEventCount: Int
    var workspaceGeneration: UUID
    var teamID: String?
    var dayStart: Date
    var calendarAllowed: Bool
    var upcomingSignature: [String]
  }

  struct CacheEntry {
    var key: CacheKey
    var overview: FolderOverview
  }

  enum KnowledgeKind: Sendable {
    case decision
    case openQuestion
  }

  static let sectionLimit = 3

  var nextMeeting: NextMeeting?
  var remainingTasks: [Task] = []
  var openQuestions: [Knowledge] = []
  var decisions: [Knowledge] = []
  var recentFiles: [File] = []
  var showsBuildKnowledgeRow = false

  var hasContent: Bool {
    nextMeeting != nil || !remainingTasks.isEmpty || !openQuestions.isEmpty
      || !decisions.isEmpty || !recentFiles.isEmpty || showsBuildKnowledgeRow
  }

  /// Overdue tasks first, then by due date and title. Completed and unrelated
  /// tasks never reach the overview.
  static func tasks(
    from tasks: [MemoraTask],
    recordIDs: Set<UUID>,
    startOfToday: Date,
    limit: Int = sectionLimit
  ) -> [Task] {
    func overdue(_ task: MemoraTask) -> Bool {
      guard let due = task.dueDate else { return false }
      return due < startOfToday
    }
    let selected = tasks
      .filter { !$0.isCompleted && $0.meetingID.map(recordIDs.contains) == true }
      .sorted { lhs, rhs in
        let leftOverdue = overdue(lhs)
        let rightOverdue = overdue(rhs)
        if leftOverdue != rightOverdue { return leftOverdue }
        switch (lhs.dueDate, rhs.dueDate) {
        case let (left?, right?) where left != right: return left < right
        case (_?, nil): return true
        case (nil, _?): return false
        default: break
        }
        let titleOrder = lhs.title.localizedStandardCompare(rhs.title)
        if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
        return lhs.id.uuidString < rhs.id.uuidString
      }
      .prefix(limit)
    return selected.map {
      Task(id: $0.id, title: $0.title, assignee: $0.assignee, dueDate: $0.dueDate,
           isOverdue: overdue($0))
    }
  }

  /// Current decisions or open questions only; proposals, rejected rows and
  /// superseded values never appear. Source titles are the original records.
  static func knowledge(
    from items: [KnowledgeItem],
    sourceTitles: [UUID: String],
    kind: KnowledgeKind,
    limit: Int = sectionLimit
  ) -> [Knowledge] {
    let selected = items
      .filter { item in
        guard item.isCurrent else { return false }
        switch kind {
        case .decision: return item.isEffectiveDecision
        case .openQuestion: return item.isOpenQuestion
        }
      }
      .sorted { lhs, rhs in
        if lhs.effectiveAt != rhs.effectiveAt { return lhs.effectiveAt > rhs.effectiveAt }
        return lhs.id.uuidString < rhs.id.uuidString
      }
      .prefix(limit)
    return selected.map { item in
      var seen: Set<UUID> = []
      var titles: [String] = []
      for id in item.sourceIDs where seen.insert(id).inserted {
        if let title = sourceTitles[id], !title.isEmpty { titles.append(title) }
      }
      return Knowledge(id: item.id, text: item.currentValue,
                       sourceTitle: titles.isEmpty ? nil : titles.joined(separator: "・"))
    }
  }
}
