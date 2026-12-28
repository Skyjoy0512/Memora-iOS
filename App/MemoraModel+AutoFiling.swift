import Foundation

extension MemoraModel {
  func filingRules(inFolder folderID: UUID) -> [MeetingAutoFilingRule] {
    autoFilingRules
      .filter { $0.folderID == folderID }
      .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
  }

  func autoFilingRule(forSeriesKey key: String) -> MeetingAutoFilingRule? {
    guard !key.isEmpty else { return nil }
    return autoFilingRules.first { $0.matches(seriesKey: key) }
  }

  /// Which rule, if any, owns a recording from this calendar event. An
  /// identifier change or two rules claiming the same series is reported to
  /// the caller as a candidate, never acted on by itself.
  func autoFilingMatch(for series: MeetingSeriesIdentity) -> MeetingSeriesMatch {
    MeetingSeriesResolver.resolve(series, in: autoFilingRules)
  }

  /// The folder a recording started from this calendar event belongs in. A rule
  /// whose folder was deleted, that was paused, or that only looks like the
  /// series under a changed identifier never files anything.
  func autoFilingFolder(forEventID eventID: String) -> UUID? {
    // An existing rule keeps filing even if the calendar no longer reports the
    // occurrence as recurring; only creating a new rule requires recurrence.
    guard let series = CalendarService.series(forEventID: eventID) else { return nil }
    let identity = MeetingSeriesIdentity(
      externalIdentifier: series.externalIdentifier,
      calendarIdentifier: series.calendarIdentifier,
      title: series.title,
      recurrenceSummary: series.recurrenceSummary,
      isRecurring: series.isRecurring
    )
    guard case .exact(let rule) = autoFilingMatch(for: identity),
          rule.isEnabled, rule.isRecurring != false, space(id: rule.folderID) != nil else { return nil }
    return rule.folderID
  }

  /// Adds or replaces the rule for one series. A folder can hold several series;
  /// each series points at one folder. Accepting a series again under a new
  /// identifier updates the rule that described it, instead of leaving a stale
  /// duplicate that might claim the next recording.
  @discardableResult
  func saveAutoFilingRule(folderID: UUID, series: CalendarEventSeries, title: String) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: folderID) != nil, !series.externalIdentifier.isEmpty,
          series.isRecurring else { return false }
    let rule = MeetingAutoFilingRule(folderID: folderID, series: series, title: title)
    var candidate = autoFilingRules.filter {
      $0.seriesKey != series.externalIdentifier && $0.id != replacingRuleID(for: rule)
    }
    candidate.insert(rule, at: 0)
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return false }
    autoFilingRules = candidate
    return true
  }

  /// The one rule this series would replace: the same identifier, or the same
  /// calendar, title and recurrence under an older identifier.
  private func replacingRuleID(for rule: MeetingAutoFilingRule) -> UUID? {
    if let existing = autoFilingRules.first(where: { $0.matches(seriesKey: rule.seriesKey) }) {
      return existing.id
    }
    guard let fingerprint = rule.fingerprint else { return nil }
    let sameSeries = autoFilingRules.filter { $0.fingerprint == fingerprint }
    return sameSeries.count == 1 ? sameSeries[0].id : nil
  }

  @discardableResult
  func setAutoFilingRule(_ id: UUID, isEnabled: Bool) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = autoFilingRules.firstIndex(where: { $0.id == id }),
          autoFilingRules[index].isEnabled != isEnabled else {
      return autoFilingRules.contains(where: { $0.id == id })
    }
    var candidate = autoFilingRules
    candidate[index].isEnabled = isEnabled
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return false }
    autoFilingRules = candidate
    return true
  }

  @discardableResult
  func removeAutoFilingRule(_ id: UUID) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let index = autoFilingRules.firstIndex(where: { $0.id == id }) else { return false }
    let removed = autoFilingRules[index]
    let candidate = autoFilingRules.filter { $0.id != id }
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return false }
    autoFilingRules = candidate
    scheduleUndo(UndoAction(message: "「\(removed.title)」の自動振り分けを削除しました") { [weak self] in
      guard let self, !self.isRestoring, self.currentTeamID == nil, self.isStoreWritable(),
            !self.autoFilingRules.contains(where: { $0.id == id }) else { return false }
      var restored = self.autoFilingRules
      restored.insert(removed, at: min(index, restored.count))
      guard self.persistNow(restored, forKey: StorageKey.autoFilingRules) else { return false }
      self.autoFilingRules = restored
      return true
    } finalize: {})
    return true
  }

  /// Records that a rule filed a meeting, so the folder's rule list can say when
  /// it last acted.
  func noteAutoFilingRuleUsed(seriesKey: String, meetingID: UUID) {
    guard let index = autoFilingRules.firstIndex(where: { $0.matches(seriesKey: seriesKey) }) else { return }
    var candidate = autoFilingRules
    candidate[index].lastFiledAt = .now
    candidate[index].lastMeetingID = meetingID
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return }
    autoFilingRules = candidate
  }

  /// Offers the rule once, and only when the calendar still identifies the
  /// series as recurring. If the event cannot be read, nothing is asked and
  /// nothing is saved.
  func prepareAutoFilingOffer(meetingID: UUID, folderID: UUID) {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let meeting = meeting(id: meetingID),
          let eventID = meeting.calendarEventID,
          let folder = space(id: folderID),
          let series = CalendarService.series(forEventID: eventID),
          series.isRecurring else { return }
    let identity = MeetingSeriesIdentity(
      externalIdentifier: series.externalIdentifier,
      calendarIdentifier: series.calendarIdentifier,
      title: series.title,
      recurrenceSummary: series.recurrenceSummary,
      isRecurring: series.isRecurring
    )
    let match = autoFilingMatch(for: identity)
    if case .exact(let rule) = match, rule.folderID == folderID { return }
    let offer = AutoFilingOffer(
      meetingID: meetingID,
      folderID: folderID,
      folderName: folder.name,
      title: meeting.displayTitle,
      seriesKey: series.externalIdentifier,
      calendarIdentifier: series.calendarIdentifier,
      recurrenceSummary: series.recurrenceSummary,
      replacesExistingRule: match.rule != nil
    )
    // The same meeting moved again replaces the pending question rather than
    // stacking one behind another.
    if pendingAutoFilingOffer?.meetingID != meetingID || pendingAutoFilingOffer?.folderID != folderID {
      pendingAutoFilingOffer = offer
    }
  }

  func acceptAutoFilingOffer(_ offer: AutoFilingOffer) -> Bool {
    saveAutoFilingRule(
      folderID: offer.folderID,
      series: CalendarEventSeries(
        externalIdentifier: offer.seriesKey,
        calendarIdentifier: offer.calendarIdentifier,
        title: offer.title,
        isRecurring: true,
        recurrenceSummary: offer.recurrenceSummary
      ),
      title: offer.title
    )
  }
}
