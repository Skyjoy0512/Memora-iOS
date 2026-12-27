import Foundation

extension MemoraModel {
  /// Collects everything a journal-scoped question may read: visible notes and
  /// photos, completed tasks in the period, calendar events when allowed and
  /// consented, and meetings in the period. Throws cancellation or
  /// `contextChanged` when the state it depended on moved meanwhile.
  func prepareJournalAnswerContext(
    for period: JournalQueryPeriod,
    requestID: UUID,
    cloud: Bool,
    allowedMeetings: [Meeting],
    taskPool: [MemoraTask]
  ) async throws -> JournalAnswerContext {
    guard !isRestoring, !isStoreProtected, currentTeamID == nil else {
      throw AIAnswerFailure.contextChanged
    }
    let visibility = JournalAnswerContext.Visibility.current()
    let revision = calendarContextRevision
    let interval = period.interval()

    var events: [JournalCalendarEvent] = []
    var consentGranted = false
    let calendarEligible = visibility.includeCalendar
      && integrationIsEnabled("calendar")
      && CalendarService.access == .granted
    if calendarEligible {
      CalendarService.beginAIObservation()
      let loaded = await CalendarService.events(in: interval, calendarIdentifiers: visibility.calendarIDs)
      guard !Task.isCancelled else { throw CancellationError() }
      guard Self.journalCalendarStateMatches(visibility, revision: revision, in: self) else {
        throw AIAnswerFailure.contextChanged
      }
      if !loaded.isEmpty {
        if cloud {
          let shareable = JournalAnswerContext.calendarEventsForAnswer(loaded)
          let approval = CalendarSharePrompt.approval(messageID: requestID,
            targetLine: JournalAnswerContext.calendarTargetLine(for: period))
          let approved = await requestJournalCalendarShare(approval)
          guard !Task.isCancelled else { throw CancellationError() }
          guard Self.journalCalendarStateMatches(visibility, revision: revision, in: self) else {
            throw AIAnswerFailure.contextChanged
          }
          if approved {
            events = shareable
            consentGranted = true
          }
        } else {
          events = loaded
          consentGranted = true
        }
      }
    }
    guard JournalAnswerContext.Visibility.current() == visibility else {
      throw AIAnswerFailure.contextChanged
    }

    let periodMeetings = Self.meetings(in: .journal(period), from: allowedMeetings)
      .filter { !cloud || allowsRecordAccess($0.id, purpose: .cloudAI) }
    var taskPoolByID: [UUID: MemoraTask] = [:]
    for task in tasks { taskPoolByID[task.id] = task }
    for task in taskPool { taskPoolByID[task.id] = task }
    let allTasks = Array(taskPoolByID.values)
    let visible = JournalDigest.visible(
      meetings: periodMeetings,
      entries: lifeLogEntries,
      tasks: allTasks,
      events: events,
      includeRecordings: visibility.includeRecordings,
      includeCalendar: visibility.includeCalendar,
      includePhotos: visibility.includePhotos,
      hiddenIDs: visibility.hiddenIDs
    )
    let entries = visible.entries.filter { entry in
      period.contains(entry.occurredAt)
        && allowsJournalAccess(entry, purpose: cloud ? .cloudAI : .onDeviceAI)
    }
    let tasksInPeriod = visible.tasks.filter { task in
      task.isCompleted
        && task.completedAt.map { period.contains($0) } == true
        && (!cloud || allowsTaskAccess(task, purpose: .cloudAI))
    }
    let eventsInPeriod = visible.events.filter {
      $0.start < interval.end && $0.end > interval.start
    }
    let meetingsInPeriod = visible.meetings.filter { period.contains($0.createdAt) }
    return JournalAnswerContext(
      period: period,
      meetings: meetingsInPeriod,
      entries: entries,
      tasks: tasksInPeriod,
      events: eventsInPeriod,
      visibility: visibility,
      calendarRevision: revision,
      calendarConsentGranted: consentGranted
    )
  }

  /// Re-checks the journal data the prompt names once more before it is sent.
  func journalAnswerContextIsCurrent(_ context: JournalAnswerContext, cloud: Bool) -> Bool {
    guard !isRestoring, !isStoreProtected, currentTeamID == nil else { return false }
    guard JournalAnswerContext.Visibility.current() == context.visibility else { return false }
    guard context.meetings.allSatisfy({ record in
      guard let current = meeting(id: record.id) else { return false }
      return current == record
        && context.period.contains(record.createdAt)
        && (!cloud || allowsRecordAccess(record.id, purpose: .cloudAI))
    }) else { return false }
    guard context.entries.allSatisfy({ entry in
      guard let current = lifeLogEntries.first(where: { $0.id == entry.id }) else { return false }
      return current == entry
        && context.period.contains(entry.occurredAt)
        && allowsJournalAccess(current, purpose: cloud ? .cloudAI : .onDeviceAI)
    }) else { return false }
    guard context.tasks.allSatisfy({ task in
      guard let current = self.task(id: task.id) else { return false }
      return current == task && current.isCompleted
        && current.completedAt.map { context.period.contains($0) } == true
        && (!cloud || allowsTaskAccess(current, purpose: .cloudAI))
    }) else { return false }
    if !context.events.isEmpty {
      let interval = context.period.interval()
      guard CalendarService.access == .granted,
            integrationIsEnabled("calendar"),
            context.visibility.includeCalendar,
            context.calendarRevision == calendarContextRevision,
            !cloud || (context.calendarConsentGranted && context.events.count <= JournalAnswerContext.maximumCalendarEvents),
            context.events.allSatisfy({ $0.start < interval.end && $0.end > interval.start }) else { return false }
    }
    return true
  }

  /// The shared calendar-share consent card, attached to the question sheet
  /// rather than an agent reply. Returns false when declined or cancelled.
  func requestJournalCalendarShare(_ approval: AgentApproval) async -> Bool {
    guard !Task.isCancelled else { return false }
    let approved = await agentApprovalWaiter.wait(id: approval.id) {
      pendingAgentApproval = approval
    } dismiss: { [weak self] in
      if self?.pendingAgentApproval?.id == approval.id { self?.pendingAgentApproval = nil }
    }
    guard !Task.isCancelled else { return false }
    return approved == true
  }

  private static func journalCalendarStateMatches(
    _ visibility: JournalAnswerContext.Visibility,
    revision: UUID,
    in model: MemoraModel
  ) -> Bool {
    model.calendarContextRevision == revision
      && CalendarService.access == .granted
      && model.integrationIsEnabled("calendar")
      && JournalAnswerContext.Visibility.current() == visibility
  }
}
