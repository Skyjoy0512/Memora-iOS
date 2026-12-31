import Foundation

extension MemoraModel {
  /// One cached overview per folder. The key includes every data revision,
  /// workspace, day boundary and calendar snapshot that can change its rows;
  /// a body call on the same revision only compares the key and returns it.
  func folderOverview(
    forFolder folderID: UUID,
    upcomingMeetings: [UpcomingMeeting] = [],
    calendarAllowed: Bool = false,
    now: Date = .now
  ) -> FolderOverview {
    access(keyPath: \.meetings)
    access(keyPath: \.spaces)
    access(keyPath: \.tasks)
    access(keyPath: \.documents)
    access(keyPath: \.projectSources)
    access(keyPath: \.knowledgeItems)
    access(keyPath: \.knowledgeEvidence)
    access(keyPath: \.knowledgeEvents)

    let dayStart = Calendar.current.startOfDay(for: now)
    let upcomingSignature = calendarAllowed
      ? upcomingMeetings.map { "\($0.id)|\($0.title)|\($0.start.timeIntervalSinceReferenceDate)" }
      : []
    let key = FolderOverview.CacheKey(
      folderID: folderID,
      collectionRevision: collectionSearchRevision,
      tasksRevision: tasksRevision,
      knowledgeRevision: knowledgeContentRevision,
      knowledgeItemCount: knowledgeItems.count,
      knowledgeEvidenceCount: knowledgeEvidence.count,
      knowledgeEventCount: knowledgeEvents.count,
      workspaceGeneration: aiWorkspaceGeneration,
      teamID: currentTeamID,
      dayStart: dayStart,
      calendarAllowed: calendarAllowed,
      upcomingSignature: upcomingSignature
    )
    if let cached = folderOverviewCache[folderID], cached.key == key {
      return cached.overview
    }

    var overview = FolderOverview()
    guard space(id: folderID) != nil else {
      folderOverviewCache[folderID] = FolderOverview.CacheEntry(key: key, overview: overview)
      return overview
    }

    let records = meetings.map {
      ProjectTaskList.Record(id: $0.id, spaceID: $0.spaceID, folderIDs: $0.folderIDs)
    }
    let recordIDs = ProjectTaskList.recordIDs(
      projectID: folderID,
      descendantFolderIDs: descendantFolderIDs(of: folderID),
      records: records)
    // No model is asked: the newest note already has this sentence on its cover.
    let newest = meetings
      .filter { recordIDs.contains($0.id) && $0.status == .ready
        && $0.activeSummaryVersion?.presentation?.line?.isEmpty == false }
      .max { $0.createdAt < $1.createdAt }
    if let newest, let line = newest.activeSummaryVersion?.presentation?.line {
      overview.standing = .init(text: line, source: "\(MinutesDateFormat.shortDate(newest.createdAt))のノートから")
    }

    let taskSection = FolderOverview.taskSection(
      from: tasks, recordIDs: recordIDs, startOfToday: dayStart)
    overview.remainingTasks = taskSection.items
    overview.remainingTaskCount = taskSection.total

    let scope = knowledgeScope(forFolder: folderID)
    let readable = readableKnowledge(knowledgeItems, scope: scope, purpose: .onDeviceAI)
    var sourceTitles: [UUID: String] = [:]
    for item in readable {
      for sourceID in item.sourceIDs where sourceTitles[sourceID] == nil {
        if let meeting = meeting(id: sourceID) {
          sourceTitles[sourceID] = meeting.displayTitle
        } else if let source = source(id: sourceID) {
          sourceTitles[sourceID] = source.title
        }
      }
    }
    let questionSection = FolderOverview.knowledgeSection(
      from: readable, sourceTitles: sourceTitles, kind: .openQuestion)
    overview.openQuestions = questionSection.items
    overview.openQuestionCount = questionSection.total
    let decisionSection = FolderOverview.knowledgeSection(
      from: readable, sourceTitles: sourceTitles, kind: .decision)
    overview.decisions = decisionSection.items
    overview.decisionCount = decisionSection.total
    overview.showsBuildKnowledgeRow = overview.openQuestions.isEmpty && overview.decisions.isEmpty
      && canBuildKnowledge(forFolder: folderID)

    let summaries = folderSummaries()
    overview.subfolders = childFolders(of: folderID)
      .prefix(FolderOverview.sectionLimit)
      .map { child in
        FolderOverview.Subfolder(id: child.id, name: child.name, symbol: child.symbol,
                                 countSummary: summaries[child.id].countSummary)
      }

    overview.recentFiles = entries(inFolder: folderID).prefix(FolderOverview.sectionLimit).map { entry in
      let ref: LibraryEntryRef
      var sourceThumbnail: FolderOverview.SourceThumbnail?
      switch entry {
      case .meeting(let meeting):
        ref = LibraryEntryRef(kind: .meeting, id: meeting.id, date: meeting.createdAt)
      case .source(let value):
        ref = LibraryEntryRef(kind: .source, id: value.id, date: value.createdAt)
        sourceThumbnail = FolderOverview.SourceThumbnail(
          reference: value.thumbnailReference,
          icon: value.icon,
          serviceAssetName: value.service?.assetName)
      case .document(let document):
        ref = LibraryEntryRef(kind: .document, id: document.id, date: document.updatedAt)
      }
      return FolderOverview.File(ref: ref, title: entry.title, kindLabel: entry.kindLabel,
                                 detailLabel: recentFileDetail(for: entry),
                                 icon: entry.icon, sourceThumbnail: sourceThumbnail)
    }

    if calendarAllowed {
      for event in upcomingMeetings {
        guard let brief = meetingBrief(for: event, folderID: folderID) else { continue }
        let unresolved = brief.openQuestions.count
          + brief.currentOpenQuestions.filter { !brief.openQuestions.contains($0) }.count
        overview.nextMeeting = FolderOverview.NextMeeting(
          eventID: event.id,
          title: event.title,
          start: event.start,
          openTaskCount: brief.openTasks.count,
          openQuestionCount: unresolved
        )
        break
      }
    }

    folderOverviewCache[folderID] = FolderOverview.CacheEntry(key: key, overview: overview)
    return overview
  }

  /// One quiet metadata line for a recent file in the folder overview.
  private func recentFileDetail(for entry: LibraryEntry) -> String {
    let calendar = Calendar.current
    func day(_ date: Date) -> String {
      if calendar.isDateInToday(date) { return "今日" }
      if calendar.isDateInYesterday(date) { return "昨日" }
      return MemoraFormat.shortDate(date)
    }
    switch entry {
    case .meeting(let meeting):
      var parts = ["\(day(meeting.createdAt)) \(MemoraFormat.meetingTime(meeting.createdAt))"]
      if meeting.duration > 0 { parts.append(MemoraFormat.durationLabel(meeting.duration)) }
      return parts.joined(separator: " · ")
    case .source(let source):
      return "\(source.kindLabel) · \(day(source.createdAt))"
    case .document(let document):
      let kind = document.kind == .slides ? "スライド" : "文書"
      return "\(kind) · \(day(document.updatedAt)) \(MemoraFormat.meetingTime(document.updatedAt))"
    }
  }
}
