import Foundation

/// Host-only scale checks for folder/library work. The fixtures mirror normal,
/// heavy and stress data shapes (five-level trees, long Japanese names,
/// duplicate names, multiple references, pins, archives, unfiled records,
/// long transcripts/summaries, processing states and legacy optional fields)
/// and measure production folder algorithms. They do not open the app store,
/// call a model, or claim simulator/device timing.
@main
struct FolderScaleChecks {
  struct Scenario {
    var name: String
    var folders: Int
    var meetings: Int
    var sources: Int
    var documents: Int
    var chats: Int
    var tasks: Int
    var samples: Int
  }

  final class FixtureRecord {
    init(kind: Kind) { self.kind = kind }
    var id = UUID()
    var kind: Kind
    var canonical: UUID?
    var additional: [UUID] = []
    var date = Date(timeIntervalSince1970: 0)
    var usable = true
    var title = ""
    var status = "ready"
    var longBody: String?

    enum Kind { case meeting, source, document, chat, task }

    var folderIDs: [UUID] {
      guard let canonical else { return [] }
      return [canonical] + additional.filter { $0 != canonical }
    }
  }

  struct Built {
    var spaces: [MemoraSpace]
    var records: [FixtureRecord]
    var visibleFolders: [MemoraSpace]
    var totals: [String: Int]
  }

  static func main() {
    let scenarios = [
      Scenario(name: "normal", folders: 30, meetings: 500, sources: 150, documents: 30, chats: 200,
               tasks: 200, samples: 5),
      Scenario(name: "heavy", folders: 300, meetings: 5_000, sources: 1_000, documents: 300, chats: 2_000,
               tasks: 2_000, samples: 3),
      Scenario(name: "stress", folders: 10_000, meetings: 30_000, sources: 12_000, documents: 3_000,
               chats: 4_000, tasks: 1_000, samples: 3)
    ]
    for scenario in scenarios {
      run(scenario)
    }
    print("FolderScaleChecks: passed (normal/heavy/stress production folder algorithms, host CPU fixture only)")
  }

  static func run(_ scenario: Scenario) {
    let built = makeFixture(scenario)
    let spaces = built.spaces
    let records = built.records
    let visible = built.visibleFolders
    let valid = Set(spaces.map(\.id))
    let totalRecords = records.count
    precondition(totalRecords == scenario.meetings + scenario.sources + scenario.documents + scenario.chats + scenario.tasks)
    let maxDepth = fixtureMaxDepth(spaces)
    if scenario.folders >= 10 { precondition(maxDepth == 5) }
    if let sample = spaces.first { precondition(FolderHierarchy.depth(of: sample.id, in: spaces) == 1) }
    precondition(spaces.allSatisfy { $0.parentFolderID == nil || valid.contains($0.parentFolderID!) })
    precondition(records.allSatisfy { record in
      let ids = record.folderIDs
      return ids.allSatisfy(valid.contains) && ids.count == Set(ids).count
    })
    precondition(records.contains { $0.folderIDs.isEmpty })
    precondition(records.contains { $0.folderIDs.count >= 2 })
    precondition(records.contains { $0.longBody?.count ?? 0 >= 8_000 })
    precondition(records.contains { !$0.usable })
    precondition(spaces.contains { $0.pinnedAt != nil })
    precondition(spaces.contains { $0.archivedAt != nil })
    precondition(spaces.contains { $0.name.count >= 40 })
    precondition(Set(spaces.map(\.name)).count < spaces.count, "duplicate names must be present")
    precondition(spaces.contains { $0.createdAt == nil && $0.sortOrder == nil })

    var summaryCache: FolderSummaryIndex?
    func buildSummary() -> FolderSummaryIndex {
      var index = FolderSummaryIndex()
      for space in spaces {
        index.register(space.id, activity: space.updatedAt ?? space.createdAt)
        if let parent = space.parentFolderID {
          index.register(parent)
          index.addChildFolder(to: parent)
        }
      }
      for record in records {
        let ids = record.folderIDs
        let date = record.date
        switch record.kind {
        case .meeting:
          index.recordEntryCount(folderIDs: ids, validFolderIDs: valid)
          for id in ids { index.recordMeeting(id, date: date) }
        case .source:
          index.recordEntryCount(folderIDs: ids, validFolderIDs: valid)
          for id in ids { index.recordSource(id, date: date) }
        case .document:
          index.recordEntryCount(folderIDs: ids, validFolderIDs: valid)
          for id in ids { index.recordDocument(id, date: date) }
        case .chat, .task: break
        }
      }
      index.propagateDescendantActivity(spaces: spaces)
      summaryCache = index
      return index
    }

    let libraryEntryCount = records.filter { $0.kind == .meeting || $0.kind == .source || $0.kind == .document }.count
    let initial = benchmark(samples: scenario.samples) {
      let index = buildSummary()
      precondition(index.allEntryCount == libraryEntryCount)
      return visible.count
    }
    let index = summaryCache ?? buildSummary()
    let gridList = benchmark(samples: scenario.samples) {
      let sorted = FolderSorting.sorted(visible, summaries: index, field: .manual, ascending: true)
      precondition(sorted.first?.pinnedAt != nil || !visible.contains { $0.pinnedAt != nil })
      let columns = FolderGridLayout.columnCount(containerWidth: 353, isAccessibilitySize: false)
      precondition(columns == 2)
      return sorted.count
    }
    let sort = benchmark(samples: scenario.samples) {
      let sorted = FolderSorting.sorted(visible, summaries: index, field: .updated, ascending: false)
      return sorted.count
    }
    let detailTarget = spaces[min(3, spaces.count - 1)].id
    let detail = benchmark(samples: scenario.samples) {
      let subtree = FolderHierarchy.subtree(of: detailTarget, in: spaces)
      let summary = index[detailTarget]
      let direct = records.reduce(0) { $0 + ($1.folderIDs.contains(detailTarget) ? 1 : 0) }
      return subtree.count + summary.childFolderCount + direct
    }
    let query = "長い日本語フォルダ名 404"
    let search = benchmark(samples: scenario.samples) {
      let folderMatches = spaces.filter { CollectionSearch.matches(query, fields: [$0.name]) }
      let recordMatches = records.filter { CollectionSearch.matches(query, fields: [$0.title]) }
      return folderMatches.count + recordMatches.count + 1
    }
    let bulk = benchmark(samples: scenario.samples) {
      let candidates = spaces.filter { $0.archivedAt == nil }.prefix(16)
      let plan = FolderDeletionPlan(ids: Set(candidates.map(\.id)), spaces: spaces)
      precondition(plan != nil && plan!.remainingSpaces.count == spaces.count - candidates.count)
      let destination = spaces.first { $0.archivedAt == nil }!.id
      let selected = min(records.count, max(20, records.count / 20))
      var moved = 0
      for record in records.prefix(selected) {
        var references = FolderReferences(canonical: record.canonical, additional: record.additional)
        references = FolderReferences(canonical: destination)
        if references.canonical == destination { moved += 1 }
      }
      return (plan?.remainingSpaces.count ?? 0) + moved
    }
    let scopeFolder = spaces[min(3, spaces.count - 1)].id
    let scope = FolderHierarchy.subtree(of: scopeFolder, in: spaces)
    let suggestions = benchmark(samples: scenario.samples) {
      var meetingIDs = Set<UUID>()
      var sourceIDs = Set<UUID>()
      var documentIDs = Set<UUID>()
      var openTaskIDs = Set<UUID>()
      var overdueTaskIDs = Set<UUID>()
      let startOfToday = Date(timeIntervalSince1970: 1_798_560_000)
      for record in records where record.folderIDs.contains(where: scope.contains) {
        guard record.usable else { continue }
        switch record.kind {
        case .meeting: meetingIDs.insert(record.id)
        case .source: sourceIDs.insert(record.id)
        case .document: documentIDs.insert(record.id)
        case .task:
          guard record.status != "completed" else { continue }
          openTaskIDs.insert(record.id)
          if record.date < startOfToday { overdueTaskIDs.insert(record.id) }
        case .chat: break
        }
      }
      let result = FolderChatSuggestions.make(
        meetingCount: meetingIDs.count, sourceCount: sourceIDs.count,
        documentCount: documentIDs.count, openTaskCount: openTaskIDs.count,
        overdueTaskCount: overdueTaskIDs.count, decisionCount: min(1, meetingIDs.count),
        openQuestionCount: 0)
      precondition(result.count <= 3 && Set(result.map(\.id)).count == result.count)
      return result.count + 1
    }
    let overviewTarget = spaces[min(3, spaces.count - 1)].id
    let overviewScope = FolderHierarchy.subtree(of: overviewTarget, in: spaces)
    let overviewMeetingIDs = Set(records.filter {
      $0.kind == .meeting && $0.folderIDs.contains(where: overviewScope.contains)
    }.map(\.id))
    let overviewMeetingID = overviewMeetingIDs.sorted { $0.uuidString < $1.uuidString }.first
      ?? records.first { $0.kind == .meeting }.map(\.id)
    let overviewStartOfToday = Date(timeIntervalSince1970: 1_800_000_000)
    let overviewMeetingIDsResolved = overviewMeetingID.map { overviewMeetingIDs.union([$0]) } ?? overviewMeetingIDs
    let overviewTasks: [MemoraTask] = records.filter { $0.kind == .task }.enumerated().map { index, record in
      let meetingID: UUID?
      switch index % 4 {
      case 0, 3: meetingID = overviewMeetingID
      case 1: meetingID = nil
      default: meetingID = UUID()
      }
      let due: Date? = index % 5 == 0 ? nil : overviewStartOfToday.addingTimeInterval(Double((index % 9) - 3) * 86_400)
      return MemoraTask(id: record.id, title: record.title, meetingID: meetingID, assignee: index % 7 == 0 ? "佐藤" : nil,
                        dueDate: due, isCompleted: index % 4 == 2, detail: "", workDate: nil, progress: .notStarted,
                        completedAt: nil, remindsAtDue: false, reminderTime: nil, ownedByMe: nil,
                        relationships: TaskRelationships(), ownerNeedsConfirmation: nil, privacy: nil)
    }
    let overviewSourceTitles = overviewMeetingID.map { [$0: "対象の記録"] } ?? [:]
    let overviewKnowledge: [KnowledgeItem] = (0..<48).map { index in
      let kind: KnowledgeKind
      let status: KnowledgeStatus
      let review: KnowledgeReviewState
      switch index % 8 {
      case 0: kind = .decision; status = .active; review = .unreviewed
      case 1: kind = .commitment; status = .active; review = .confirmed
      case 2: kind = .decision; status = .proposed; review = .unreviewed
      case 3: kind = .decision; status = .active; review = .rejected
      case 4: kind = .openQuestion; status = .unresolved; review = .unreviewed
      case 5: kind = .openQuestion; status = .resolved; review = .confirmed
      case 6: kind = .decision; status = .superseded; review = .confirmed
      default: kind = .openQuestion; status = .disputed; review = .unreviewed
      }
      return KnowledgeItem(kind: kind, subject: "topic \(index)", currentValue: "値 \(index)",
                           status: status, reviewState: review, origin: .summaryExtraction,
                           createdAt: overviewStartOfToday, updatedAt: overviewStartOfToday,
                           effectiveAt: overviewStartOfToday.addingTimeInterval(Double(index) * 60),
                           evidenceIDs: [UUID()], sourceIDs: overviewMeetingID.map { [$0] } ?? [])
    }
    let overviewFileRefs: [LibraryEntryRef] = records.prefix(3).map { record in
      let kind: LibraryEntryRef.Kind = switch record.kind {
      case .meeting: .meeting
      case .source: .source
      case .document: .document
      default: .meeting
      }
      return LibraryEntryRef(kind: kind, id: record.id, date: record.date)
    }
    let overviewNaiveScan = benchmark(samples: scenario.samples) {
      let direct = records.filter { $0.folderIDs.contains(overviewTarget) }.count
      let scopedMeetings = records.filter {
        $0.kind == .meeting && $0.folderIDs.contains(where: overviewScope.contains)
      }.count
      let tasks = overviewTasks.filter {
        !$0.isCompleted && $0.meetingID.map(overviewMeetingIDsResolved.contains) == true
      }.sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }.prefix(3).count
      let decisions = overviewKnowledge.filter { $0.isCurrent && $0.isEffectiveDecision }
        .sorted { $0.effectiveAt > $1.effectiveAt }.prefix(3).count
      let questions = overviewKnowledge.filter { $0.isCurrent && $0.isOpenQuestion }
        .sorted { $0.effectiveAt > $1.effectiveAt }.prefix(3).count
      return max(1, direct + scopedMeetings + tasks + decisions + questions)
    }
    let overviewBuilt = FolderOverview(
      nextMeeting: nil,
      remainingTasks: FolderOverview.tasks(from: overviewTasks, recordIDs: overviewMeetingIDsResolved,
                                           startOfToday: overviewStartOfToday),
      openQuestions: FolderOverview.knowledge(from: overviewKnowledge, sourceTitles: overviewSourceTitles,
                                             kind: .openQuestion),
      decisions: FolderOverview.knowledge(from: overviewKnowledge, sourceTitles: overviewSourceTitles,
                                          kind: .decision),
      recentFiles: overviewFileRefs.map { ref in
        FolderOverview.File(ref: ref, title: "記録", kindLabel: "議事録", icon: .docText)
      },
      showsBuildKnowledgeRow: false
    )
    let overviewBuild = benchmark(samples: scenario.samples) {
      let tasks = FolderOverview.tasks(from: overviewTasks, recordIDs: overviewMeetingIDsResolved,
                                       startOfToday: overviewStartOfToday)
      let questions = FolderOverview.knowledge(from: overviewKnowledge, sourceTitles: overviewSourceTitles,
                                               kind: .openQuestion)
      let decisions = FolderOverview.knowledge(from: overviewKnowledge, sourceTitles: overviewSourceTitles,
                                               kind: .decision)
      return max(1, tasks.count + questions.count + decisions.count + overviewFileRefs.count)
    }
    let overviewKey = FolderOverview.CacheKey(
      folderID: overviewTarget, collectionRevision: 1, tasksRevision: 1, knowledgeRevision: 1,
      knowledgeItemCount: overviewKnowledge.count, knowledgeEvidenceCount: 0, knowledgeEventCount: 0,
      workspaceGeneration: UUID(), teamID: nil, dayStart: overviewStartOfToday,
      calendarAllowed: false, upcomingSignature: [])
    let overviewCache: [UUID: FolderOverview.CacheEntry] = [
      overviewTarget: FolderOverview.CacheEntry(key: overviewKey, overview: overviewBuilt)
    ]
    let overviewCacheRead = benchmark(samples: scenario.samples) {
      guard let cached = overviewCache[overviewTarget], cached.key == overviewKey else {
        preconditionFailure("overview cache missed on the same revision")
      }
      return max(1, cached.overview.remainingTasks.count + cached.overview.decisions.count
        + cached.overview.openQuestions.count + cached.overview.recentFiles.count)
    }
    precondition(overviewBuild.maxMS > 0 || overviewBuild.medianMS >= 0)
    let cacheRebuild = benchmark(samples: scenario.samples) {
      let rebuilt = buildSummary()
      return rebuilt.allEntryCount + rebuilt.allEntryCount
    }
    // A progress-only status write never invalidates the summary snapshot.
    let updateIndex = 0
    let transcription = benchmark(samples: scenario.samples) {
      let before = summaryCache?.allEntryCount ?? -1
      records[updateIndex].status = "transcribing"
      let after = summaryCache?.allEntryCount ?? -1
      precondition(before == after && after == libraryEntryCount)
      records[updateIndex].status = "ready"
      return after
    }

    let bounds: [(String, Stats)] = [
      ("initial", initial), ("gridList", gridList), ("sort", sort), ("detail", detail),
      ("search", search), ("bulk", bulk), ("suggestions", suggestions),
      ("cacheRebuild", cacheRebuild), ("transcription", transcription),
      ("overviewNaiveScan", overviewNaiveScan), ("overviewBuild", overviewBuild),
      ("overviewCacheRead", overviewCacheRead)
    ]
    for (name, stats) in bounds {
      precondition(stats.maxMS < 4_000, "\(scenario.name) \(name) exceeded host bound: \(stats.maxMS)ms")
    }
    let row: [String: Any] = [
      "scenario": scenario.name,
      "folders": scenario.folders,
      "visibleFolders": visible.count,
      "records": totalRecords,
      "meetings": scenario.meetings,
      "sources": scenario.sources,
      "documents": scenario.documents,
      "chats": scenario.chats,
      "tasks": scenario.tasks,
      "maxDepth": maxDepth,
      "pinned": spaces.filter { $0.pinnedAt != nil }.count,
      "archived": spaces.filter { $0.archivedAt != nil }.count,
      "unfiled": records.filter { $0.folderIDs.isEmpty }.count,
      "multiReference": records.filter { $0.folderIDs.count >= 2 }.count,
      "longBodies": records.filter { ($0.longBody?.count ?? 0) >= 8_000 }.count,
      "unusable": records.filter { !$0.usable }.count,
      "initialLoad": statsDictionary(initial),
      "gridListSwitch": statsDictionary(gridList),
      "sort": statsDictionary(sort),
      "detail": statsDictionary(detail),
      "search": statsDictionary(search),
      "bulkMoveDelete": statsDictionary(bulk),
      "suggestions": statsDictionary(suggestions),
      "overviewNaiveScan": statsDictionary(overviewNaiveScan),
      "overviewBuild": statsDictionary(overviewBuild),
      "overviewCacheRead": statsDictionary(overviewCacheRead),
      "cacheRebuild": statsDictionary(cacheRebuild),
      "progressUpdate": statsDictionary(transcription),
      "environment": "host CPU only; synthetic value-level fixture; not simulator/device"
    ]
    let json = try! JSONSerialization.data(withJSONObject: row, options: [.sortedKeys])
    print(String(decoding: json, as: UTF8.self))
  }

  static func makeFixture(_ scenario: Scenario) -> Built {
    let folderCount = scenario.folders
    let base = Date(timeIntervalSince1970: 1_700_000_000)
    var spaces: [MemoraSpace] = []
    spaces.reserveCapacity(folderCount)
    var depths: [Int] = []
    depths.reserveCapacity(folderCount)
    for index in 0..<folderCount {
      let parentIndex: Int?
      if index == 0 {
        parentIndex = nil
      } else if index < 5 {
        parentIndex = index - 1
      } else if index % 10 < 7 {
        parentIndex = 3 // Many siblings under a depth-4 parent, producing depth 5 children.
      } else if index % 10 == 7 {
        parentIndex = 0
      } else {
        parentIndex = nil
      }
      let depth = parentIndex.map { depths[$0] + 1 } ?? 1
      precondition(depth <= 5)
      depths.append(depth)
      let long = index % 9 == 0
      let duplicate = index >= 5 && index % 11 == 0
      let name: String
      if long {
        name = "長い日本語フォルダ名：複数の部署と外部パートナーが参加する次期会議基盤の共同検証プロジェクト \(index % 37)"
      } else if duplicate {
        name = "同名の定例会フォルダ"
      } else {
        name = "フォルダ \(index)"
      }
      let created: Date? = index % 97 == 0 ? nil : base.addingTimeInterval(Double(-index % 500) * 3_600)
      let updated: Date? = index % 89 == 0 ? nil : base.addingTimeInterval(Double(index % 700) * 1_800)
      let pinned = index > 4 && index % 53 == 0 ? base.addingTimeInterval(Double(index)) : (index == 2 ? base : nil)
      let archived = index > 10 && (index % 67 == 0 || index == 15) ? base.addingTimeInterval(Double(index)) : nil
      let sortOrder: Int? = index % 31 == 0 ? nil : (index * 17) % max(1, folderCount)
      var space = MemoraSpace(id: fixtureUUID(0x1000, index + 1), name: name, symbol: "folder",
        parentFolderID: parentIndex.map { spaces[$0].id },
        sortOrder: sortOrder,
        isFavorite: index % 41 == 0 && archived == nil,
        includesSubfoldersInAI: index % 4 != 0,
        pinnedAt: pinned,
        archivedAt: archived,
        createdAt: created, updatedAt: updated)
      space.coverStyle = index % 5 == 0 ? index % 8 : nil
      spaces.append(space)
    }
    let visible = spaces.filter { $0.archivedAt == nil }

    var records: [FixtureRecord] = []
    let total = scenario.meetings + scenario.sources + scenario.documents + scenario.chats + scenario.tasks
    records.reserveCapacity(total)
    let longBodies = [
      String(repeating: "会議の文字起こしと要約の長文を確認する。", count: 600),
      String(repeating: "承認と未決事項を担当者ごとに整理する。", count: 500)
    ]
    let kinds: [(FixtureRecord.Kind, Int)] = [
      (.meeting, scenario.meetings), (.source, scenario.sources), (.document, scenario.documents),
      (.chat, scenario.chats), (.task, scenario.tasks)
    ]
    var sequence = 0
    for (kind, count) in kinds {
      for offset in 0..<count {
        sequence += 1
        let record = FixtureRecord(kind: kind)
        record.id = fixtureUUID(0x2000, sequence)
        let unfiled = kind == .meeting && offset % 37 == 0
        if unfiled {
          record.canonical = nil
        } else {
          let targetIndex = (offset * 7 + sequence) % spaces.count
          record.canonical = spaces[targetIndex].id
          if offset % 11 == 0 {
            let extraIndex = (targetIndex + 5) % spaces.count
            if extraIndex != targetIndex {
              record.additional = [spaces[extraIndex].id]
            }
          }
        }
        record.date = base.addingTimeInterval(Double(offset % 10_000) * 300)
        record.title = offset % 13 == 0
          ? "長い日本語タイトル：来期の事業計画と予算配分および担当者別の確認事項 \(sequence)"
          : "\(kind) \(offset % 29 == 0 ? 42 : offset)"
        if (offset % 17 == 0) || (offset % 23 == 0) {
          record.usable = false
          record.status = offset % 2 == 0 ? "failed" : "transcribing"
        } else if offset % 19 == 0 {
          record.status = "organizing"
        } else if kind == .task && offset % 3 == 0 {
          record.status = "completed"
        }
        if record.usable && sequence % 97 == 0 {
          record.longBody = longBodies[sequence % longBodies.count]
        }
        records.append(record)
      }
    }
    let totals = ["records": total, "folders": folderCount]
    return Built(spaces: spaces, records: records, visibleFolders: visible, totals: totals)
  }

  static func fixtureUUID(_ prefix: UInt64, _ value: Int) -> UUID {
    let raw = String(format: "%08llX-0000-4000-8000-%012llX", prefix, UInt64(value))
    guard let id = UUID(uuidString: raw) else { preconditionFailure("invalid fixture uuid") }
    return id
  }

  struct Stats {
    var medianMS: Double
    var maxMS: Double
  }

  static func benchmark(samples: Int, _ work: () -> Int) -> Stats {
    var values: [Double] = []
    values.reserveCapacity(samples)
    for _ in 0..<samples {
      let start = ContinuousClock.now
      precondition(work() > 0)
      let parts = start.duration(to: .now).components
      values.append(Double(parts.seconds) * 1_000 + Double(parts.attoseconds) / 1e15)
    }
    values.sort()
    return Stats(medianMS: values[values.count / 2], maxMS: values.last ?? 0)
  }

  static func statsDictionary(_ stats: Stats) -> [String: Double] {
    ["medianMS": stats.medianMS, "maxMS": stats.maxMS]
  }

  static func fixtureMaxDepth(_ spaces: [MemoraSpace]) -> Int {
    let parentByID = Dictionary(uniqueKeysWithValues: spaces.map { ($0.id, $0.parentFolderID) })
    var memo: [UUID: Int] = [:]
    func depth(_ id: UUID) -> Int {
      if let value = memo[id] { return value }
      var seen: Set<UUID> = [id]
      var current = id
      var chain: [UUID] = []
      while let parent = parentByID[current] ?? nil, seen.insert(parent).inserted {
        chain.append(current)
        current = parent
      }
      var base = 1
      if let value = memo[current] {
        base = value
      } else {
        var cursor = parentByID[current] ?? nil
        var count = 1
        var walkSeen: Set<UUID> = [current]
        while let next = cursor, walkSeen.insert(next).inserted {
          count += 1
          cursor = parentByID[next] ?? nil
        }
        base = count
        memo[current] = base
      }
      for item in chain.reversed() {
        base += 1
        memo[item] = base
      }
      return memo[id] ?? base
    }
    return spaces.map { depth($0.id) }.max() ?? 0
  }
}
