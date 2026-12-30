import Foundation

/// Turns the actions of one summary into tasks: the person's own go on the
/// list, unclear ones wait to be asked about, everyone else's stay with the
/// record. Homework a later meeting repeats stays one task.
struct TaskIntakePlan {
  static let myVoice = "me"

  struct Record {
    var id: UUID
    var date: Date
    var transcript: [TranscriptSegment]
    /// The cluster the registered voice matched, if any.
    var ownVoiceID: String?
    /// Everyone tagged on the record.
    var participantNames: [String] = []
    /// Earlier records of the same meeting whose tasks may be carried on.
    var earlierIDs: Set<UUID> = []
  }

  var added: [MemoraTask] = []
  var tasks: [MemoraTask]
  var changedIDs: [UUID] = []
  var mineCount = 0
  var askCount = 0

  static func make(_ actions: [SummaryActionItem], record: Record, names: [String],
                   tasks: [MemoraTask], now: Date = .now) -> TaskIntakePlan {
    var plan = TaskIntakePlan(tasks: tasks)
    let turns = turns(of: record, names: names)
    let me = me(in: record, names: names, turns: turns)
    var known = Set(tasks.filter { $0.meetingID == record.id || $0.trail?.laterMeetingIDs?.contains(record.id) == true }
      .map { SummaryActionItem.titleKey($0.title) })
    for action in actions {
      let title = action.title.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !title.isEmpty, known.insert(SummaryActionItem.titleKey(title)).inserted else { continue }
      let owner = SummaryActionItem.normalized(action.owner)
      let evidence = lines(for: title + action.detail, given: action.sourceSegmentIDs ?? [], in: turns)
      let decision = decide(.init(title: title, owner: owner, evidence: evidence), record: record, me: me, turns: turns)
      let due = action.dueDate(relativeTo: record.date)
      let suggested = due == nil ? action.suggestedDueDate(relativeTo: record.date) : nil

      if let index = plan.carriedOn(title, decision: decision, earlierIDs: record.earlierIDs, names: names) {
        if plan.tasks[index].ownedByMe == false {
          // Already said not to be theirs: the same work is not asked again.
          var task = newTask(title, action, record, decision, due, suggested, owner, now)
          task.ownedByMe = false
          task.ownerNeedsConfirmation = nil
          task.assignee = plan.tasks[index].assignee
          task.trail?.ownerSetByHand = true
          plan.added.append(task)
        } else {
          if case .mine(let reason) = decision.place, plan.tasks[index].ownerNeedsConfirmation == true {
            plan.tasks[index].ownerNeedsConfirmation = nil
            plan.tasks[index].ownedByMe = true
            plan.tasks[index].trail?.reason = reason.rawValue
          }
          plan.carry(index, to: record.id, due: due, suggested: suggested, now: now)
        }
        continue
      }
      let task = newTask(title, action, record, decision, due, suggested, owner, now)
      if task.ownedByMe == true { plan.mineCount += 1 }
      if task.ownerNeedsConfirmation == true { plan.askCount += 1 }
      plan.added.append(task)
    }
    // Newest first, keeping the meeting's own order.
    plan.tasks = plan.added + plan.tasks
    return plan
  }

  /// Looks again at the tasks of one record after its voices got names. Only
  /// what the app decided by itself moves; anything the person settled stays.
  static func reconsidered(record: Record, names: [String], tasks: [MemoraTask]) -> [MemoraTask] {
    let turns = turns(of: record, names: names)
    let me = me(in: record, names: names, turns: turns)
    return tasks.map { task in
      guard task.meetingID == record.id, !task.isCompleted, let trail = task.trail, trail.reason != nil,
            trail.ownerSetByHand != true, trail.movedAt == nil || task.ownerNeedsConfirmation == true else { return task }
      let evidence = lines(for: task.title + task.detail, given: trail.segmentID.map { [$0.uuidString] } ?? [], in: turns)
      let decision = decide(.init(title: task.title, owner: trail.spokenOwner, evidence: evidence), record: record, me: me, turns: turns)
      var updated = task
      settle(&updated, decision, owner: trail.spokenOwner)
      return updated
    }
  }

  // MARK: - The record

  static func turns(of record: Record, names: [String]) -> [TaskIntake.Turn] {
    let mine = Set(([ "自分" ] + names).map(TaskIntake.bare).filter { !$0.isEmpty })
    return record.transcript.map { segment in
      let isNamed = segment.speakerIsCertain
      let isMe = isNamed ? mine.contains(TaskIntake.bare(segment.speaker))
        : segment.speakerID != nil && segment.speakerID == record.ownVoiceID
      return TaskIntake.Turn(id: segment.id.uuidString,
        speakerID: isMe ? myVoice : segment.speakerID ?? (isNamed ? segment.speaker : nil),
        text: segment.text, otherName: isNamed && !isMe ? segment.speaker : nil)
    }
  }

  /// The analysis heard one voice and nobody else is on the record: a memo to
  /// oneself. Without the analysis a meeting looks the same, so it is asked.
  static func isOwnMemo(_ record: Record) -> Bool {
    let voices = Set(record.transcript.compactMap(\.speakerID))
    let heard = record.transcript.filter { $0.speakerID != nil }.count
    return voices.count == 1 && record.participantNames.isEmpty && heard * 10 >= record.transcript.count * 9
      && record.transcript.allSatisfy { !$0.speakerIsCertain || TaskIntake.bare($0.speaker) == "自分" }
  }

  private static func decide(_ action: TaskIntake.Action, record: Record, me: TaskIntake.Me, turns: [TaskIntake.Turn]) -> TaskIntake.Decision {
    if isOwnMemo(record), action.owner.map({ TaskIntake.match($0, me: me) }) != .other {
      return TaskIntake.Decision(place: .mine(.ownMemo), turnID: action.evidence.first)
    }
    return TaskIntake.decide(action, me: me, turns: turns)
  }

  private static func me(in record: Record, names: [String], turns: [TaskIntake.Turn]) -> TaskIntake.Me {
    let mine = Set(names.map(TaskIntake.bare))
    let others = Set(record.participantNames + turns.compactMap(\.otherName)).filter { !mine.contains(TaskIntake.bare($0)) }
    return .init(names: names, speakerID: turns.contains { $0.speakerID == myVoice } ? myVoice : nil, otherNames: others.sorted())
  }

  /// The lines the summary pointed at, or the ones worded most like the action.
  static func lines(for text: String, given: [String], in turns: [TaskIntake.Turn]) -> [String] {
    let known = Set(turns.map(\.id))
    let given = given.map { $0.uppercased() }.filter(known.contains)
    if !given.isEmpty { return given }
    let target = plain(text)
    guard target.count >= 4 else { return [] }
    let ranked = turns.map { ($0.id, ActionSpeakerMatch.similarity(target, plain($0.text))) }
      .filter { $0.1 >= 0.34 }.sorted { $0.1 > $1.1 }
    guard let best = ranked.first else { return [] }
    return ranked.prefix(2).filter { best.1 - $0.1 < 0.12 }.map(\.0)
  }

  private static func plain(_ text: String) -> String {
    text.precomposedStringWithCompatibilityMapping.filter { $0.isLetter || $0.isNumber }
  }

  // MARK: - The tasks

  private static func newTask(_ title: String, _ action: SummaryActionItem, _ record: Record, _ decision: TaskIntake.Decision,
                              _ due: Date?, _ suggested: Date?, _ owner: String?, _ now: Date) -> MemoraTask {
    var task = MemoraTask(id: UUID(), title: title, meetingID: record.id, dueDate: due,
      dueDatePhrase: due == nil ? SummaryActionItem.normalized(action.due) : nil, suggestedDueDate: suggested,
      isCompleted: false, detail: action.detail, trail: TaskTrail(spokenOwner: owner, createdAt: now))
    settle(&task, decision, owner: owner)
    return task
  }

  private static func settle(_ task: inout MemoraTask, _ decision: TaskIntake.Decision, owner: String?) {
    var trail = task.trail ?? TaskTrail()
    if let turn = decision.turnID { trail.segmentID = UUID(uuidString: turn) }
    switch decision.place {
    case .mine(let reason):
      trail.reason = reason.rawValue
      task.ownedByMe = true
      task.ownerNeedsConfirmation = nil
      task.assignee = nil
    case .ask(let reason):
      trail.reason = reason.rawValue
      task.ownedByMe = nil
      task.ownerNeedsConfirmation = true
      task.assignee = nil
    case .recordOnly(let reason):
      trail.reason = reason.rawValue
      task.ownedByMe = false
      task.ownerNeedsConfirmation = nil
      let isSelfWord = owner.map { TaskIntake.match($0, me: .init(names: [])) == .selfWord } ?? true
      task.assignee = isSelfWord ? decision.speakerName : owner
    }
    task.trail = trail
  }

  /// The open task this action repeats, from an earlier record of the meeting.
  private func carriedOn(_ title: String, decision: TaskIntake.Decision, earlierIDs: Set<UUID>, names: [String]) -> Int? {
    if case .recordOnly = decision.place { return nil }
    let candidates = tasks.enumerated().filter { _, task in
      guard !task.isCompleted, let id = task.meetingID, earlierIDs.contains(id) else { return false }
      return TaskOwnership.isMine(task, names: names) || task.ownerNeedsConfirmation == true || task.trail?.ownerSetByHand == true
    }
    let open = candidates.map { TaskIntake.Open(id: $0.element.id, title: $0.element.title, due: $0.element.dueDate, seriesID: "series") }
    guard let same = TaskIntake.existing(for: .init(title: title, evidence: []), seriesID: "series", open: open) else { return nil }
    return tasks.firstIndex { $0.id == same.id }
  }

  private mutating func carry(_ index: Int, to recordID: UUID, due: Date?, suggested: Date?, now: Date) {
    var task = tasks[index]
    var trail = task.trail ?? TaskTrail()
    trail.laterMeetingIDs = (trail.laterMeetingIDs ?? []) + [recordID]
    trail.movedAt = now
    if trail.dueSetByHand != true, let due, due != task.dueDate {
      trail.earlierDueDate = task.dueDate
      task.dueDate = due
      task.dueDatePhrase = nil
      task.suggestedDueDate = nil
    } else if task.dueDate == nil, let suggested {
      task.suggestedDueDate = suggested
    }
    task.trail = trail
    tasks[index] = task
    changedIDs.append(task.id)
  }
}
