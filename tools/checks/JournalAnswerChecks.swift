import Foundation

struct Meeting: Hashable {
  var id = UUID()
  var createdAt = Date.now
}

enum MediaFiles {
  static func writePhoto(_ data: Data, thumbnailMaxSide: Int? = nil) -> String? { nil }
}

enum JournalDigest {
  static func calendarIdentifiers(_ stored: String) -> [String]? {
    let ids = stored.split(separator: "\n").map(String.init)
    return ids.isEmpty ? nil : ids
  }
}

enum MemoraIcon {
  case noteText, photo, calendar, location
}

struct AgentApproval {
  var messageID: UUID
  var icon: MemoraIcon
  var title: String
  var lines: [String]
  var confirmTitle: String
}

@main
struct JournalAnswerChecks {
  static func main() {
    let defaults = UserDefaults.standard
    let keys = [JournalPreferences.includeRecordingsKey, JournalPreferences.includeCalendarKey,
                JournalPreferences.includePhotosKey, JournalPreferences.hiddenIDsKey,
                "memora.journal.calendarIDs"]
    let old = keys.map { defaults.object(forKey: $0) }
    defer {
      for (key, value) in zip(keys, old) {
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
      }
    }
    defaults.set(false, forKey: JournalPreferences.includeRecordingsKey)
    defaults.set(true, forKey: JournalPreferences.includeCalendarKey)
    defaults.set(false, forKey: JournalPreferences.includePhotosKey)
    defaults.set("entry-one\ncompletedTask-two", forKey: JournalPreferences.hiddenIDsKey)
    defaults.set("calA\ncalB", forKey: "memora.journal.calendarIDs")
    let visibility = JournalAnswerContext.Visibility.current()
    precondition(!visibility.includeRecordings && visibility.includeCalendar && !visibility.includePhotos)
    precondition(visibility.hiddenIDs == ["entry-one", "completedTask-two"])
    precondition(visibility.calendarIDs == ["calA", "calB"])

    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 20, hour: 12))!
    let period = JournalQueryPeriod(mode: .day, date: day)
    let memo = LifeLogEntry(id: UUID(), createdAt: day, title: "朝の散歩メモ", summary: "朝の風が気持ちよかった。",
      source: .iphone, meetingID: nil, kind: .memo)
    let photo = LifeLogEntry(id: UUID(), createdAt: day.addingTimeInterval(60), title: "昼の写真", summary: "空が青い。",
      source: .iphone, meetingID: nil, kind: .photo)
    let location = LifeLogEntry(id: UUID(), createdAt: day.addingTimeInterval(120), title: "秘密の場所", summary: "自宅",
      source: .iphone, meetingID: nil, kind: .location, locationName: "自宅")
    let task = MemoraTask(id: UUID(), title: "議事録の共有を確認する", isCompleted: true,
      completedAt: day.addingTimeInterval(5 * 3_600))
    let startOfDay = calendar.startOfDay(for: day)
    let event = JournalCalendarEvent(eventIdentifier: "event", start: startOfDay.addingTimeInterval(10 * 3_600),
      end: startOfDay.addingTimeInterval(11 * 3_600), title: "開発定例", isAllDay: false,
      calendarTitle: "仕事カレンダー", calendarColor: nil, location: "会議室A")
    let context = JournalAnswerContext(period: period, meetings: [], entries: [memo, photo, location],
      tasks: [task], events: [event], visibility: visibility, calendarRevision: UUID(), calendarConsentGranted: true)
    precondition(!context.isEmpty)
    let rendered = context.rendered(budget: 4_000)
    for expected in ["ジャーナル（この日",
                     "朝の散歩メモ", "朝の風が気持ちよかった",
                     "昼の写真", "空が青い",
                     "議事録の共有を確認する",
                     "開発定例", "10:00", "11:00"] {
      precondition(rendered.contains(expected), "missing journal context: \(expected)")
    }
    for forbidden in ["秘密の場所", "自宅", "会議室A", "仕事カレンダー"] {
      precondition(!rendered.contains(forbidden), "journal prompt leaked location/calendar metadata: \(forbidden)")
    }
    let bounded = context.rendered(budget: 70)
    precondition(bounded.count <= 70 && !bounded.isEmpty)
    let empty = JournalAnswerContext(period: period, meetings: [], entries: [], tasks: [], events: [],
      visibility: visibility, calendarRevision: UUID(), calendarConsentGranted: false)
    precondition(empty.isEmpty && empty.rendered(budget: 1_000).isEmpty)

    let automaticEvents = (0..<31).map { index in
      JournalCalendarEvent(eventIdentifier: "preview-\(index)", start: day.addingTimeInterval(Double(index) * 60),
        end: day.addingTimeInterval(Double(index) * 60 + 30), title: "予定\(index)", isAllDay: false,
        calendarTitle: "仕事", calendarColor: nil, location: nil)
    }
    precondition(JournalAnswerContext.calendarEventsForAnswer(automaticEvents).count == 30)
    precondition(JournalAnswerContext.maximumCalendarEvents == 30)

    // A question match on a late day wins the budget first; the remaining slot
    // is chosen across days from the start instead of silently keeping only
    // the oldest lines. Dropped lines are reported as partial.
    let weekEntries = (0..<5).map { offset in
      LifeLogEntry(id: UUID(), createdAt: day.addingTimeInterval(Double(offset - 4) * 86_400),
        title: offset == 4 ? "特別" : "通常", summary: "", source: .iphone, meetingID: nil, kind: .memo)
    }
    let weekContext = JournalAnswerContext(period: JournalQueryPeriod(mode: .week, date: day),
      meetings: [], entries: weekEntries,
      tasks: [], events: [], visibility: visibility, calendarRevision: UUID(), calendarConsentGranted: false)
    let selected = weekContext.rendered(budget: 55, matching: ["特別"])
    precondition(selected.text.contains("特別") && selected.text.contains("11月16日"))
    precondition(!selected.text.contains("11月17日") && selected.omittedCount == 3 && selected.isPartial)

    let approval = CalendarSharePrompt.approval(messageID: UUID(), targetLine: "対象日: 2026-11-20")
    precondition(approval.title == "予定を選択中のAIへ共有" && approval.confirmTitle == "共有する")
    precondition(approval.lines == ["対象日: 2026-11-20",
      "共有する内容: 予定名・開始/終了日時・終日設定（最大30件）。"])
    precondition(JournalAnswerContext.calendarTargetLine(for: period) == "対象日: 2026-11-20")
    precondition(period.emptyMessage == "この日の記録はまだありません")
    let week = JournalQueryPeriod(mode: .week, date: day)
    precondition(JournalAnswerContext.calendarTargetLine(for: week) == "対象期間: 2026-11-16〜2026-11-22")
    precondition(week.emptyMessage == "この週の記録はまだありません")
    let month = JournalQueryPeriod(mode: .month, date: day)
    precondition(JournalAnswerContext.calendarTargetLine(for: month) == "対象期間: 2026-11-01〜2026-11-30")
    precondition(month.emptyMessage == "11月の記録はまだありません")

    let modelSource = try! String(contentsOfFile: "App/MemoraModel+JournalAnswer.swift", encoding: .utf8)
    for token in ["JournalDigest.visible", "allowsJournalAccess(entry, purpose: cloud ? .cloudAI : .onDeviceAI)",
                  "CalendarService.access == .granted", "integrationIsEnabled(\"calendar\")",
                  "CalendarSharePrompt.approval", "requestJournalCalendarShare",
                  "journalAnswerContextIsCurrent", "calendarConsentGranted", "taskPool",
                  "calendarEventsForAnswer", "messageID: requestID", "events.count <= JournalAnswerContext.maximumCalendarEvents"] {
      precondition(modelSource.contains(token), "journal answer wiring missing: \(token)")
    }
    let aiSource = try! ["App/MemoraModel+AI.swift", "App/MemoraModel+AIAnswer.swift",
      "App/MemoraModel+AIContext.swift", "App/MemoraModel+AIHistory.swift"]
      .map { try! String(contentsOfFile: $0, encoding: .utf8) }.joined(separator: "\n")
    for token in ["prepareJournalAnswerContext", "requestID: request.id", "snapshot.period.emptyMessage",
                  "journalAnswerContextIsCurrent", "journalContext.map", "if journalContext == nil",
                  "journalContext: journalContext", "rendered(budget: journalBudget, matching: words)",
                  "期間内の記録が多いため、一部だけ見ました。"] {
      precondition(aiSource.contains(token), "journal answer integration missing: \(token)")
    }
    let requestSource = aiSource
    precondition(requestSource.contains("isJournal ? \"\" : String(personal.prefix"))
    precondition(requestSource.contains("if !isJournal, !history.isEmpty"))
    let viewSource = try! String(contentsOfFile: "App/AIQuestionView.swift", encoding: .utf8)
    precondition(viewSource.contains("AgentApprovalCard(approval: approval)"))
    precondition(viewSource.contains("approval.messageID == submitted?.id"))
    precondition(viewSource.contains("resolveAgentApproval(false, approvalID: approval.id)"))
    let calendarSource = try! String(contentsOfFile: "App/CalendarService.swift", encoding: .utf8)
    precondition(calendarSource.contains("static func events(in interval: DateInterval"))
    print("JournalAnswerChecks: passed (journal prompt visibility/render/location guard, 800/empty bounds, calendar consent wording & period labels, answer/knowledge/history wiring)")
  }
}
