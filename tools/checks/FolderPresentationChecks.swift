import Foundation

@main
struct FolderPresentationChecks {
  static func main() {
    checkGridWidths()
    checkDisplayModes()
    checkSummary()
    checkSorting()
    checkHierarchy()
    checkDeletionPlan()
    checkChatSuggestions()
    checkLegacyDecode()
    checkScale()
    print("FolderPresentationChecks: passed (2 columns at 375/393/440 content widths, responsive iPad columns, accessibility single column, pinned-first persisted sorting, single-pass summary counts, production folder-name search, content-based chat suggestions, 500/1k/5k/10k folder aggregation under bounds; host fixture only)")
  }

  static func checkGridWidths() {
    // Content widths after the shared 20pt screen inset on each side.
    for width in [CGFloat(335), 353, 400] {
      let columns = FolderGridLayout.columnCount(containerWidth: width, isAccessibilitySize: false)
      precondition(columns == 2, "expected 2 columns at \(width), got \(columns)")
      let cardWidth = (width - 12) / 2
      precondition(cardWidth >= 148)
    }
    precondition(FolderGridLayout.columnCount(containerWidth: 280, isAccessibilitySize: false) == 1)
    precondition(FolderGridLayout.columnCount(containerWidth: 728, isAccessibilitySize: false) == 4)
    precondition(FolderGridLayout.columnCount(containerWidth: 984, isAccessibilitySize: false) == 6)
    precondition(FolderGridLayout.columnCount(containerWidth: 1200, isAccessibilitySize: false) == 6)
    for width in [CGFloat(335), 353, 400, 728] {
      precondition(FolderGridLayout.columnCount(containerWidth: width, isAccessibilitySize: true) == 1)
    }
  }

  static func checkDisplayModes() {
    precondition(FolderDisplayMode.grid.rawValue == "grid")
    precondition(FolderDisplayMode.list.rawValue == "list")
    precondition(FolderDisplayMode.grid.toggleTitle == "リスト表示")
    precondition(FolderDisplayMode.list.toggleTitle == "グリッド表示")
    precondition(FolderDisplayMode.grid.toggleIcon == .listBulletRectangle)
    precondition(FolderDisplayMode.list.toggleIcon == .squareGrid2x2)
  }

  static func checkSummary() {
    var empty = FolderSummary()
    precondition(empty.countSummary == "空のフォルダ")
    empty.childFolderCount = 2
    precondition(empty.countSummary == "フォルダ 2")
    empty.meetingCount = 4
    empty.sourceCount = 1
    empty.documentCount = 3
    precondition(empty.countSummary == "議事録 4 · 資料 1 · 成果物 3 · フォルダ 2")

    var index = FolderSummaryIndex()
    let old = Date(timeIntervalSince1970: 100)
    let new = Date(timeIntervalSince1970: 500)
    index.register(folder(1), activity: old)
    index.recordMeeting(folder(1), date: new)
    index.recordSource(folder(1), date: old)
    index.recordDocument(folder(1), date: new)
    index.addChildFolder(to: folder(1))
    let summary = index[folder(1)]
    precondition(summary.meetingCount == 1 && summary.sourceCount == 1 && summary.documentCount == 1)
    precondition(summary.childFolderCount == 1)
    precondition(summary.latestActivity == new)
    precondition(index[UUID()].isEmpty)

    // Entry counts are built without materializing entries; a deletion's
    // descendant activity reaches every ancestor but never changes counts.
    let cardCounts = FolderSummary(meetingCount: 6, sourceCount: 2, documentCount: 2)
    precondition(cardCounts.countSummary == "議事録 6 · 資料 2 · 成果物 2")
    precondition(cardCounts.cardCountSummary.contains("\u{00A0}"))

    var counts = FolderSummaryIndex()
    let known = Set([folder(1), folder(2)])
    counts.recordEntryCount(folderIDs: [folder(1)], validFolderIDs: known)
    counts.recordEntryCount(folderIDs: [UUID()], validFolderIDs: known)
    precondition(counts.allEntryCount == 2 && counts.unfiledEntryCount == 1)

    let parent = space("Parent", order: 0, created: 10, pinned: nil)
    var child = space("Child", order: 0, created: 10, pinned: nil)
    child.parentFolderID = parent.id
    let activity = Date(timeIntervalSince1970: 900)
    var tree = FolderSummaryIndex()
    tree.register(parent.id, activity: Date(timeIntervalSince1970: 10))
    tree.register(child.id, activity: activity)
    tree.addChildFolder(to: parent.id)
    tree.propagateDescendantActivity(spaces: [parent, child])
    precondition(tree[parent.id].latestActivity == activity)
    precondition(tree[parent.id].childFolderCount == 1)
    precondition(tree[child.id].latestActivity == activity)
  }

  static func checkSorting() {
    let a = space("Alpha", order: 1, created: 200, pinned: nil)
    let b = space("beta", order: 0, created: 100, pinned: nil)
    let c = space("Gamma", order: 2, created: 300, pinned: Date(timeIntervalSince1970: 10))
    var index = FolderSummaryIndex()
    index.register(a.id, activity: Date(timeIntervalSince1970: 400))
    index.register(b.id, activity: Date(timeIntervalSince1970: 500))
    index.register(c.id, activity: Date(timeIntervalSince1970: 100))
    let all = [a, b, c]
    precondition(FolderSorting.sorted(all, summaries: index, field: .updated, ascending: false).map(\.name) == ["Gamma", "beta", "Alpha"])
    precondition(FolderSorting.sorted(all, summaries: index, field: .updated, ascending: true).map(\.name) == ["Gamma", "Alpha", "beta"])
    precondition(FolderSorting.sorted(all, summaries: index, field: .created, ascending: false).map(\.name) == ["Gamma", "Alpha", "beta"])
    precondition(FolderSorting.sorted(all, summaries: index, field: .created, ascending: true).map(\.name) == ["Gamma", "beta", "Alpha"])
    precondition(FolderSorting.sorted(all, summaries: index, field: .name, ascending: true).map(\.name) == ["Gamma", "Alpha", "beta"])
    precondition(FolderSorting.sorted(all, summaries: index, field: .name, ascending: false).map(\.name) == ["Gamma", "beta", "Alpha"])

    // Equal dates fall back to the manual sort order, then name and id.
    let tie1 = space("Tie B", order: 1, created: 50, pinned: nil)
    let tie2 = space("Tie A", order: 1, created: 50, pinned: nil)
    let tie3 = space("Tie C", order: 0, created: 50, pinned: nil)
    let ties = FolderSorting.sorted([tie1, tie2, tie3], summaries: FolderSummaryIndex(), field: .created, ascending: false)
    precondition(ties.map(\.name) == ["Tie C", "Tie A", "Tie B"])

    // Manual mode ignores direction, keeps pinned first, and restores the
    // stored order without discarding it while an automatic sort is active.
    let manualA = space("Manual A", order: 2, created: 1, pinned: nil)
    let manualB = space("Manual B", order: 0, created: 2, pinned: nil)
    let manualPinned = space("Manual Pinned", order: 9, created: 3, pinned: Date(timeIntervalSince1970: 1))
    let manual = [manualA, manualB, manualPinned]
    precondition(FolderSorting.sorted(manual, summaries: FolderSummaryIndex(), field: .manual, ascending: true).map(\.name)
      == ["Manual Pinned", "Manual B", "Manual A"])
    precondition(FolderSorting.sorted(manual, summaries: FolderSummaryIndex(), field: .manual, ascending: false).map(\.name)
      == ["Manual Pinned", "Manual B", "Manual A"])
    let group = FolderSorting.manualGroup(for: manualA, in: manual)
    precondition(group.map(\.name) == ["Manual B", "Manual A"])
    let pinnedGroup = FolderSorting.manualGroup(for: manualPinned, in: manual)
    precondition(pinnedGroup.map(\.name) == ["Manual Pinned"])
    precondition(!FolderSortField.manual.usesDirection && FolderSortField.name.usesDirection)
  }

  static func checkHierarchy() {
    let root = space("Root", order: 0, created: 0, pinned: nil)
    var childA = space("Child A", order: 2, created: 0, pinned: nil)
    var childB = space("Child B", order: 1, created: 0, pinned: nil)
    var pinned = space("Pinned", order: 5, created: 0, pinned: Date(timeIntervalSince1970: 1))
    childA.parentFolderID = root.id
    childB.parentFolderID = root.id
    pinned.parentFolderID = root.id
    let children = FolderHierarchy.children(of: root.id, in: [root, childA, childB, pinned])
    precondition(children.map(\.name) == ["Pinned", "Child B", "Child A"])
    precondition(FolderHierarchy.depth(of: childA.id, in: [root, childA]) == 2)
  }

  static func checkDeletionPlan() {
    let parent = space("Parent", order: 0, created: 0, pinned: nil)
    var child = space("Child", order: 1, created: 0, pinned: nil)
    var grandchild = space("Grandchild", order: 2, created: 0, pinned: nil)
    var survivor = space("Survivor", order: 1, created: 0, pinned: nil)
    let sibling = space("Sibling", order: 0, created: 0, pinned: nil)
    child.parentFolderID = parent.id
    grandchild.parentFolderID = child.id
    survivor.parentFolderID = parent.id
    let spaces = [parent, child, grandchild, survivor, sibling]

    // Deleting a parent and child together promotes the survivor directly to
    // the surviving ancestor, and a missing target refuses the whole plan.
    let plan = FolderDeletionPlan(ids: [parent.id, child.id], spaces: spaces)!
    precondition(plan.removedIDs == Set([parent.id, child.id]))
    precondition(plan.fallback(for: child.id) == nil)
    precondition(plan.remainingSpaces.map(\.id) == [grandchild.id, survivor.id, sibling.id])
    precondition(plan.remainingSpaces.first { $0.id == grandchild.id }?.parentFolderID == nil)
    precondition(plan.remainingSpaces.first { $0.id == survivor.id }?.parentFolderID == nil)
    precondition(plan.remainingSpaces.first { $0.id == grandchild.id }?.sortOrder == 2)
    precondition(plan.remainingSpaces.first { $0.id == survivor.id }?.sortOrder == 1)
    precondition(plan.remainingSpaces.first { $0.id == sibling.id }?.sortOrder == 0)
    precondition(FolderDeletionPlan(ids: [parent.id, UUID()], spaces: spaces) == nil)
    precondition(FolderDeletionPlan(ids: [], spaces: spaces) == nil)

    var leaf = space("Leaf", order: 0, created: 0, pinned: nil)
    leaf.parentFolderID = child.id
    let nested = FolderDeletionPlan(ids: [child.id], spaces: spaces + [leaf])!
    precondition(nested.fallback(for: child.id) == parent.id)
    precondition(nested.remainingSpaces.first { $0.id == leaf.id }?.parentFolderID == parent.id)
    precondition(nested.remainingSpaces.contains { $0.id == parent.id })

    // Removing a root-level folder with no survivor sends children to root.
    let rootPlan = FolderDeletionPlan(ids: [parent.id], spaces: spaces)!
    precondition(rootPlan.fallback(for: parent.id) == nil)
    precondition(rootPlan.remainingSpaces.first { $0.id == child.id }?.parentFolderID == nil)
    precondition(rootPlan.remainingSpaces.first { $0.id == survivor.id }?.parentFolderID == nil)
  }

  static func checkChatSuggestions() {
    // An empty folder offers no prompts; it must not invent content.
    precondition(FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 0, documentCount: 0,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 0).isEmpty)
    // Priority: open questions, overdue tasks, changed meetings, decisions,
    // then reference documents/sources, with at most three prompts.
    let priority = FolderChatSuggestions.make(
      meetingCount: 3, sourceCount: 2, documentCount: 2,
      openTaskCount: 1, overdueTaskCount: 1, decisionCount: 1, openQuestionCount: 1)
    precondition(priority.count == 3)
    precondition(priority.map(\.text) == [
      "決まっていない課題を整理して",
      "期限を過ぎているタスクを確認して",
      "前回の会議から変わった点は？"
    ])
    precondition(Set(priority.map(\.id)).count == priority.count)
    precondition(!priority.contains { $0.text.contains("資料") || $0.text.contains("参考資料") })
    let decisions = FolderChatSuggestions.make(
      meetingCount: 1, sourceCount: 0, documentCount: 0,
      openTaskCount: 0, decisionCount: 1, openQuestionCount: 0)
    precondition(decisions.map(\.text) == ["直近の決定事項をまとめて", "このフォルダの経緯をまとめて"])
    let sourceOnly = FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 1, documentCount: 0,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 0)
    precondition(sourceOnly.map(\.text) == ["この資料の要点をまとめて"])
    let sourcesAndDocuments = FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 2, documentCount: 2,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 0)
    precondition(sourcesAndDocuments.map(\.text) == ["資料の違いを比較して", "成果物の内容を比較して"])
    precondition(FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 1, documentCount: 0,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 1).map(\.text)
      == ["決まっていない課題を整理して", "この資料の要点をまとめて"])
    precondition(FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 0, documentCount: 0,
      openTaskCount: 2, decisionCount: 0, openQuestionCount: 0).map(\.text)
      == ["未対応のタスクを整理して"])
    precondition(FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 0, documentCount: 0,
      openTaskCount: 1, overdueTaskCount: 1, decisionCount: 0, openQuestionCount: 0).map(\.text)
      == ["期限を過ぎているタスクを確認して", "未対応のタスクを整理して"])
    precondition(FolderChatSuggestions.make(
      meetingCount: 1, sourceCount: 0, documentCount: 0,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 0).map(\.text)
      == ["このフォルダの経緯をまとめて"])
    precondition(FolderChatSuggestions.make(
      meetingCount: 0, sourceCount: 0, documentCount: 1,
      openTaskCount: 0, decisionCount: 0, openQuestionCount: 0).map(\.text)
      == ["成果物の要点をまとめて"])
  }

  static func checkLegacyDecode() {
    // Folders saved before timestamps, pin and cover fields existed keep decoding.
    let legacy = #"{"id":"11111111-1111-4111-8111-111111111111","name":"旧フォルダ","symbol":"folder"}"#
    let decoded = try! JSONDecoder().decode(MemoraSpace.self, from: Data(legacy.utf8))
    precondition(decoded.name == "旧フォルダ" && decoded.createdAt == nil && decoded.updatedAt == nil)
    precondition(decoded.pinnedAt == nil && decoded.parentFolderID == nil)
    precondition(decoded.coverStyle == nil)
    var updated = decoded
    updated.createdAt = Date(timeIntervalSince1970: 100)
    updated.updatedAt = Date(timeIntervalSince1970: 200)
    updated.coverStyle = 3
    let encoded = try! JSONEncoder().encode(updated)
    let roundTrip = try! JSONDecoder().decode(MemoraSpace.self, from: encoded)
    precondition(roundTrip.createdAt == updated.createdAt && roundTrip.updatedAt == updated.updatedAt)
    precondition(roundTrip.coverStyle == 3)
  }

  static func checkScale() {
    for (folders, entries) in [(500, 1_250), (1_000, 2_500), (5_000, 12_500), (10_000, 25_000), (10_000, 50_000)] {
      let clock = ContinuousClock()
      var spaces: [MemoraSpace] = []
      spaces.reserveCapacity(folders)
      for i in 0..<folders {
        spaces.append(MemoraSpace(id: UUID(), name: "Folder \(i)", symbol: "folder",
                                  parentFolderID: nil, sortOrder: i,
                                  createdAt: Date(timeIntervalSince1970: Double(i)),
                                  updatedAt: Date(timeIntervalSince1970: Double(i))))
      }
      let started = clock.now
      var index = FolderSummaryIndex()
      for space in spaces {
        index.register(space.id, activity: space.updatedAt)
        if let parent = space.parentFolderID { index.addChildFolder(to: parent) }
      }
      for i in 0..<entries {
        let folder = spaces[i % spaces.count].id
        let date = Date(timeIntervalSince1970: Double(i))
        switch i % 3 {
        case 0: index.recordMeeting(folder, date: date)
        case 1: index.recordSource(folder, date: date)
        default: index.recordDocument(folder, date: date)
        }
      }
      let build = started.duration(to: clock.now)
      let sortStarted = clock.now
      let sorted = FolderSorting.sorted(spaces, summaries: index, field: .updated, ascending: false)
      let sort = sortStarted.duration(to: clock.now)
      let filterStarted = clock.now
      let matches = spaces.filter { CollectionSearch.matches("Folder 12", fields: [$0.name]) }
      let filter = filterStarted.duration(to: clock.now)
      precondition(sorted.count == folders)
      precondition(index[spaces[0].id].meetingCount > 0)
      precondition(!spaces.isEmpty && matches.contains { $0.name == "Folder 12" })
      let buildSeconds = seconds(build)
      let sortSeconds = seconds(sort)
      let filterSeconds = seconds(filter)
      precondition(buildSeconds < 2.0, "summary build exceeded bound at \(folders): \(buildSeconds)")
      precondition(sortSeconds < 1.0, "sorting exceeded bound at \(folders): \(sortSeconds)")
      precondition(filterSeconds < 1.0, "folder filter exceeded bound at \(folders): \(filterSeconds)")
      print(String(format: "FolderPresentationChecks scale: folders=%d entries=%d summary=%.3fs sort=%.3fs filter=%.3fs (host CPU, not device)", folders, entries, buildSeconds, sortSeconds, filterSeconds))
    }
  }

  static func seconds(_ duration: Duration) -> Double {
    Double(duration.components.seconds) + Double(duration.components.attoseconds) / 1e18
  }

  static func folder(_ seed: UInt8) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-4000-8000-%012X", seed))!
  }

  static func space(_ name: String, order: Int, created: TimeInterval, pinned: Date?) -> MemoraSpace {
    MemoraSpace(id: UUID(), name: name, symbol: "folder", sortOrder: order,
                pinnedAt: pinned, createdAt: Date(timeIntervalSince1970: created))
  }
}
