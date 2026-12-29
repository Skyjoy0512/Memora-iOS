#if DEBUG
import Foundation

/// Debug-only folder set for reviewing dense grids, long names, empty folders
/// and large counts. Every item has a fixed ID and date, and nothing here is
/// compiled into a Release build.
enum FolderReviewSamples {
  static let referenceDate: Date = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone.current
    return calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 10))!
  }()

  static func id(_ value: Int) -> UUID {
    UUID(uuidString: "A8F20000-0000-4000-8000-" + String(format: "%012X", value))!
  }

  private struct Spec {
    var id: Int
    var name: String
    var parent: Int?
    var symbol = "folder.folder"
    var pinned = false
    var favorite = false
    var archived = false
    var meetings = 0
    var sources = 0
    var documents = 0
  }

  private static let specs: [Spec] = [
    Spec(id: 1001, name: "事業戦略", symbol: "folder.chart-column", pinned: true, meetings: 6, sources: 2, documents: 2),
    Spec(id: 1002, name: "プロダクト開発", symbol: "folder.wrench", favorite: true, meetings: 12, sources: 2, documents: 2),
    Spec(id: 1003, name: "営業定例会", symbol: "folder.handshake", meetings: 6),
    Spec(id: 1004, name: "新規事業企画", symbol: "folder.rocket", meetings: 3, sources: 1, documents: 1),
    Spec(id: 1005, name: "デザインレビュー", symbol: "folder.palette", favorite: true, meetings: 2, documents: 1),
    Spec(id: 1006, name: "マーケティング", symbol: "folder.megaphone", sources: 6),
    Spec(id: 1007, name: "採用面談", symbol: "folder.briefcase", meetings: 1),
    Spec(id: 1008, name: "経営会議", symbol: "folder.scale", meetings: 100, documents: 3),
    Spec(id: 1009, name: "競合調査", symbol: "folder.globe", sources: 6, documents: 1),
    Spec(id: 1010, name: "顧客インタビュー", symbol: "folder.heart", favorite: true, meetings: 6, documents: 1),
    Spec(id: 1011, name: "2026年度下期事業戦略および中期経営計画", symbol: "folder.book-open", pinned: true, meetings: 2),
    Spec(id: 1012, name: "personal-notes-2026-Q4-weekly-review-archive-0123456789abcdef", symbol: "folder"),
    Spec(id: 1013, name: "個人メモ", symbol: "folder.lightbulb", documents: 1),
    Spec(id: 1014, name: "事業戦略", symbol: "folder.folder"),
    Spec(id: 1015, name: "アーカイブ済み案件", symbol: "square.stack.3d.up", archived: true, meetings: 2),
    Spec(id: 1016, name: "デザインレビュー", parent: 1002, symbol: "folder.palette", meetings: 1),
    Spec(id: 1017, name: "週次定例アーカイブ", symbol: "folder.coffee", meetings: 30),
    Spec(id: 1018, name: "UIメモ", parent: 1005, symbol: "folder.smartphone"),
  ]

  static let spaces: [MemoraSpace] = specs.enumerated().map { order, spec in
    let date = referenceDate.addingTimeInterval(-Double(order) * 3_600)
    let topLevel = specs.filter { $0.parent == nil }
    let topLevelOrder = topLevel.firstIndex { $0.id == spec.id } ?? 0
    return MemoraSpace(
      id: id(spec.id),
      name: spec.name,
      symbol: spec.symbol,
      parentFolderID: spec.parent.map(id),
      sortOrder: order,
      isFavorite: spec.favorite ? true : nil,
      includesSubfoldersInAI: nil,
      pinnedAt: spec.pinned ? date : nil,
      archivedAt: spec.archived ? date : nil,
      createdAt: date,
      updatedAt: date,
      tone: spec.parent == nil
        ? MemoraTone.assignmentOrder[topLevelOrder % MemoraTone.assignmentOrder.count].rawValue
        : nil
    )
  }

  static let meetings: [Meeting] = {
    var result: [Meeting] = []
    var nextID = 2100
    for spec in specs {
      for index in 0..<spec.meetings {
        let created = referenceDate.addingTimeInterval(-Double(index + 1) * 7_200)
        let updated = index == 0 ? created : created.addingTimeInterval(Double(index) * 600)
        let title: String
        if spec.id == 1008 {
          title = String(format: "第%03d回 経営会議 2026年度下期の重点施策と投資配分の確認", index + 1)
        } else if spec.id == 1011 {
          title = "2026年度下期事業戦略および中期経営計画の進捗確認 \(index + 1)"
        } else {
          title = "\(spec.name) 定例 \(index + 1)"
        }
        result.append(Meeting(
          id: id(nextID),
          title: title,
          createdAt: created,
          updatedAt: updated,
          duration: 1_800,
          source: .recording,
          status: .ready,
          summary: "検証用の議事録です。\(spec.name)の内容確認に使います。",
          keyPoints: [],
          decisions: [],
          openQuestions: [],
          transcript: [],
          spaceID: id(spec.id)
        ))
        nextID += 1
      }
    }
    return result
  }()

  static let documents: [MemoraDocument] = {
    var result: [MemoraDocument] = []
    var nextID = 3100
    for spec in specs {
      for index in 0..<spec.documents {
        let date = referenceDate.addingTimeInterval(-Double(index + 1) * 5_400)
        result.append(MemoraDocument(
          id: id(nextID),
          title: "\(spec.name) 成果物 \(index + 1)",
          kind: index.isMultiple(of: 3) ? .slides : .document,
          markdown: "# \(spec.name)\n\n検証用の成果物です。",
          spaceID: id(spec.id),
          createdAt: date,
          updatedAt: date
        ))
        nextID += 1
      }
    }
    return result
  }()

  static let sources: [ProjectSource] = {
    var result: [ProjectSource] = []
    var nextID = 4100
    for spec in specs {
      for index in 0..<spec.sources {
        let date = referenceDate.addingTimeInterval(-Double(index + 1) * 6_000)
        result.append(ProjectSource(
          id: id(nextID),
          projectID: id(spec.id),
          kind: .note,
          title: "\(spec.name) 参考資料 \(index + 1)",
          createdAt: date,
          updatedAt: date,
          processingStatus: .ready,
          summary: "検証用の参考資料です。"
        ))
        nextID += 1
      }
    }
    return result
  }()

  static let spaceIDs = Set(spaces.map(\.id))
  static let meetingIDs = Set(meetings.map(\.id))
  static let documentIDs = Set(documents.map(\.id))
  static let sourceIDs = Set(sources.map(\.id))
}
#endif
