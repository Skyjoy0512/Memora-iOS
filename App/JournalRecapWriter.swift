import Foundation

enum JournalRecapWriter {
  static func heading(items: [JournalRecapHighlight], isToday: Bool) -> String {
    if items.count == 1, let item = items.first {
      let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
      if !title.isEmpty, title.count <= 24 {
        switch item.kind {
        case .completedTask: return "「\(title)」を完了"
        case .memo, .photo, .record: return "「\(title)」の記録"
        case .event: return "「\(title)」の予定"
        case .location: break
        }
      }
    }
    let kinds = Set(items.map(\.kind))
    if kinds == [.completedTask] {
      return items.count == 1 ? "ひとつのタスクを完了" : "\(items.count)件のタスクを完了"
    }
    if kinds == [.record] { return "会議・録音を残した1日" }
    if kinds == [.memo] { return "言葉で残した1日" }
    if kinds == [.photo] { return "写真で残した1日" }
    if kinds == [.memo, .photo] { return "言葉と写真で残した1日" }
    if kinds == [.location] { return "場所の記録を振り返る" }
    if kinds == [.event] { return "登録した予定を振り返る" }
    return isToday ? "今日の記録をつなぐ" : "記録を重ねた1日"
  }

  static func narrative(items: [JournalRecapHighlight], calendar: Calendar) -> String {
    let windows = [(0..<6, "深夜・早朝"), (6..<12, "午前"), (12..<18, "午後"), (18..<24, "夜")]
    return windows.compactMap { hours, label -> String? in
      let records = items.filter { hours.contains(calendar.component(.hour, from: $0.date)) }
      guard !records.isEmpty else { return nil }
      return representativeItems(records, limit: 2).enumerated().map { index, item in
        let introduction = index == 0 ? "\(label)は、" : "また、"
        let description = introduction + sentence(for: item)
        guard !item.summary.isEmpty, item.kind != .completedTask else { return description }
        return description + "記録には「\(excerpt(item.summary, limit: 100))」とあります。"
      }.joined(separator: "")
    }.joined(separator: "\n\n")
  }

  static func activitySummary(items: [JournalRecapHighlight]) -> String {
    let counts = Dictionary(grouping: items, by: \.kind)
    return JournalRecapHighlight.Kind.allCases.compactMap { kind -> String? in
      guard let count = counts[kind]?.count, count > 0 else { return nil }
      let label: String
      switch kind {
      case .completedTask: label = "完了タスク"
      case .event: label = "登録した予定"
      case .location: label = "場所の記録"
      default: label = kind.label
      }
      return "\(label)\(count)件"
    }.joined(separator: " · ")
  }

  static func cardPreview(items: [JournalRecapHighlight], calendar: Calendar) -> String {
    let windows = [(0..<6, "深夜・早朝"), (6..<12, "午前"), (12..<18, "午後"), (18..<24, "夜")]
    let moments: [(String, JournalRecapHighlight)] = windows.compactMap { hours, label in
      let records = items.filter { hours.contains(calendar.component(.hour, from: $0.date)) }
      guard let item = representativeItems(records, limit: 1).first else { return nil }
      return (label, item)
    }
    if items.count == 1, let (time, item) = moments.first, !item.summary.isEmpty,
       item.kind == .memo || item.kind == .record || item.kind == .photo {
      return "\(time)の記録には「\(excerpt(item.summary, limit: 90))」とあります。"
    }
    if moments.count <= 1 {
      return narrative(items: items, calendar: calendar).replacingOccurrences(of: "\n\n", with: " ")
    }
    return moments.map { time, item in
      var concise = item
      if concise.title.count > 18 { concise.title = String(concise.title.prefix(18)) + "…" }
      return "\(time)は、" + sentence(for: concise)
    }.joined(separator: " ")
  }

  /// One honest paragraph for the week page, built only from the records it
  /// already has: decisions, completed tasks, and who was spoken with.
  static func weekSummary(
    period: ReviewPeriod,
    meetings: [Meeting],
    tasks: [MemoraTask],
    entries: [LifeLogEntry],
    spaces: [MemoraSpace],
    people: [Person],
    now: Date = .now,
    calendar: Calendar = .current
  ) -> String {
    let visibleMeetings = meetings.filter {
      period.contains($0.createdAt) && $0.createdAt <= now && !SampleContent.isSample(meetingID: $0.id)
    }
    let visibleEntries = entries.filter {
      period.contains($0.occurredAt) && $0.occurredAt <= now && !SampleContent.isSample(lifeLogEntry: $0)
    }
    let completed = tasks.filter {
      !SampleContent.isSample(task: $0) && $0.isCompleted
        && $0.completedAt.map { period.contains($0) && $0 <= now } == true
    }
    let statistics = ReviewStatistics.build(
      period: period, meetings: visibleMeetings, tasks: tasks, entries: visibleEntries
    )
    let context = JournalRecapContext.build(
      period: period, meetings: visibleMeetings, completed: completed,
      entries: visibleEntries, tasks: tasks, spaces: spaces, people: people,
      events: [], health: nil, now: now, calendar: calendar
    )
    var sentences: [String] = []
    if let decision = context.decisions.first {
      sentences.append("「\(excerpt(decision, limit: 40))」が決まりました。")
    } else if statistics.meetingCount > 0 {
      sentences.append("会議・録音が\(statistics.meetingCount)件ありました。")
    }
    if statistics.completedTaskCount > 0 {
      sentences.append("タスクを\(statistics.completedTaskCount)件完了しました。")
    }
    let peopleByID = Dictionary(uniqueKeysWithValues: people.map { ($0.id, $0) })
    var spokenCounts: [UUID: Int] = [:]
    for meeting in visibleMeetings {
      for id in Set(meeting.participantIDs ?? []) where peopleByID[id] != nil {
        spokenCounts[id, default: 0] += 1
      }
    }
    if let top = spokenCounts.max(by: { lhs, rhs in
      lhs.value == rhs.value ? lhs.key.uuidString < rhs.key.uuidString : lhs.value < rhs.value
    }), let person = peopleByID[top.key], top.value > 0 {
      sentences.append("\(person.name)とは\(top.value)回話しました。")
    }
    if sentences.isEmpty {
      let journalCount = statistics.memoCount + statistics.photoCount
      if journalCount > 0 {
        sentences.append("言葉や写真で残した記録が\(journalCount)件あります。")
      } else {
        sentences.append("この週の記録はまだありません。")
      }
    }
    return sentences.joined()
  }

  /// The short paragraph at the top of the day's recap: what was decided,
  /// whose voice was heard, and a note the person left. Built only from the
  /// recap's own grounded items.
  static func recapParagraph(for recap: JournalDailyRecap) -> String {
    if recap.isFuture { return recap.narrative }
    var sentences: [String] = []
    var usedRecordIDs: Set<UUID> = []
    let decisions = recap.context.decisions.prefix(2).map {
      "「\(excerpt($0, limit: 22))」"
    }
    if !decisions.isEmpty {
      sentences.append(decisions.joined(separator: "と") + "が決まりました。")
    } else if let first = recap.items.first {
      sentences.append(sentence(for: first))
      usedRecordIDs.insert(first.id)
    }
    let people = recap.context.people.prefix(2)
    if !people.isEmpty {
      if people.count == 1 {
        sentences.append("\(people[0])の話も聞けました。")
      } else {
        sentences.append("\(people[0])たちの話も聞けました。")
      }
    }
    if sentences.count < 2 {
      let notes = recap.items.filter {
        ($0.kind == .memo || $0.kind == .photo) && !usedRecordIDs.contains($0.id)
      }.prefix(2)
      if !notes.isEmpty {
        let titles = notes.map { "「\(excerpt($0.title, limit: 18))」" }.joined(separator: "と")
        sentences.append("\(titles)も残しました。")
      }
    }
    if sentences.isEmpty, !recap.items.isEmpty {
      return cardPreview(items: recap.items, calendar: .current)
    }
    return sentences.joined()
  }

  static func excerpt(_ source: String, limit: Int = 300) -> String {
    let overview = MarkdownBlockParser.overview(of: source)
    let plain = overview.isEmpty ? MarkdownBlockParser.plainText(source) : overview
    let compact = plain.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return compact.count > limit ? String(compact.prefix(limit)) + "…" : compact
  }

  private static func representativeItems(_ items: [JournalRecapHighlight], limit: Int) -> [JournalRecapHighlight] {
    items.sorted {
      let first = $0.priority + ($0.kind == .completedTask ? 2 : !$0.summary.isEmpty && $0.kind != .location && $0.kind != .event ? 1 : 0)
      let second = $1.priority + ($1.kind == .completedTask ? 2 : !$1.summary.isEmpty && $1.kind != .location && $1.kind != .event ? 1 : 0)
      if first != second { return first > second }
      if $0.date != $1.date { return $0.date < $1.date }
      return $0.id.uuidString < $1.id.uuidString
    }.prefix(limit).sorted { $0.date < $1.date }
  }

  private static func sentence(for item: JournalRecapHighlight) -> String {
    let title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
    let subject = title.isEmpty ? "無題の\(item.category)" : title
    switch item.kind {
    case .completedTask: return "「\(subject)」を完了しました。"
    case .record: return "「\(subject)」の会議・録音を残しました。"
    case .memo: return "「\(subject)」を書き残しました。"
    case .photo: return "「\(subject)」の写真を残しました。"
    case .location: return "「\(subject)」の場所の記録があります。"
    case .event: return "「\(subject)」の予定が登録されています。"
    }
  }
}
