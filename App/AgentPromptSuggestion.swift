import Foundation

/// Suggested requests can reference permitted sources without granting tool access.
struct AgentPromptSuggestion: Identifiable, Equatable {
  enum Kind: String {
    case brief, tasks, mail, document, priorities, knowledge
  }

  var kind: Kind
  var sourceRecordID: UUID?
  var sourceTaskID: UUID?
  var sourceTitle: String?
  /// "10:00", only for a meeting later today.
  var meetingTime: String?
  var id: String { kind.rawValue }
  var sendsOnSelection: Bool { kind == .tasks || kind == .brief }

  var title: LocalizedStringResource {
    // The words name today's own meeting or task, so the three questions are
    // different every day instead of three fixed features.
    let name = sourceTitle.map(Self.short)
    return switch kind {
    case .brief: "\(meetingTime ?? "次")の\(name ?? "会議")の前に、前回の要点は？"
    case .tasks: name.map { "「\($0)」のあと、やることは？" } ?? "ノートから、やることを拾って"
    case .mail: name.map { "「\($0)」の内容をメールにして" } ?? "会議のあとに送るメールを書いて"
    case .document: name.map { "「\($0)」を1枚の資料にして" } ?? "ノートを資料にまとめて"
    case .priorities: name.map { "「\($0)」を手伝って" } ?? "次にやることを決めて"
    case .knowledge: "決定の変更を確認する"
    }
  }

  var prompt: String {
    let subject = sourceTitle.map { "「\($0)」" } ?? "参照できる記録"
    return switch kind {
    case .brief: "\(meetingTime.map { "今日の\($0)から" } ?? "このあと")\(subject)の続きの会議があります。前回決まったこと、まだ決まっていないこと、自分の宿題を短くまとめて。"
    case .tasks: "\(subject)から決定事項と次にやることを整理し、タスク候補を作って。保存する前に内容を確認させて。"
    case .mail: "\(subject)をもとにフォローアップメールを下書きして。宛先は推測せず、本文と宛先を確認させて。送信はしないで。"
    case .document: "\(subject)の要点と出典を整理して、レポートの構成を作って。資料を保存する前に内容を確認させて。"
    case .priorities: "未完了タスク\(sourceTitle.map { "「\($0)」" } ?? "")について、関連する記録と期限から次の一歩を提案して。変更する前に確認させて。"
    case .knowledge: "確認待ちの決定変更と決まっていないことを、根拠とともに整理して。現在の値と変更候補を分けて説明して。"
    }
  }

  /// A timely suggestion shown only while the layer holds a proposal or a
  /// recent change. It stages a draft; it never sends by itself.
  static var knowledge: Self { Self(kind: .knowledge) }

  static func make(recordID: UUID? = nil, recordTitle: String? = nil,
                   taskID: UUID? = nil, taskTitle: String? = nil,
                   next: (recordID: UUID, title: String, time: String)? = nil) -> [Self] {
    let recordTitle = recordID == nil ? nil : boundedTitle(recordTitle)
    let taskTitle = taskID == nil ? nil : boundedTitle(taskTitle)
    let recordID = recordTitle == nil ? nil : recordID
    let taskID = taskTitle == nil ? nil : taskID
    let brief = next.flatMap { next in
      boundedTitle(next.title).map {
        Self(kind: .brief, sourceRecordID: next.recordID, sourceTitle: $0, meetingTime: next.time)
      }
    }
    let usual = [
      taskID.map { Self(kind: .priorities, sourceTaskID: $0, sourceTitle: taskTitle) }
        ?? Self(kind: .tasks, sourceRecordID: recordID, sourceTitle: recordTitle),
      Self(kind: .mail, sourceRecordID: recordID, sourceTitle: recordTitle),
      Self(kind: .document, sourceRecordID: recordID, sourceTitle: recordTitle)
    ]
    return Array(([brief].compactMap { $0 } + usual).prefix(3))
  }

  private static func short(_ title: String) -> String {
    title.count > 16 ? title.prefix(15) + "…" : title
  }

  private static func boundedTitle(_ title: String?) -> String? {
    guard let title else { return nil }
    let value = title.prefix(100).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    return value.isEmpty ? nil : value
  }
}
