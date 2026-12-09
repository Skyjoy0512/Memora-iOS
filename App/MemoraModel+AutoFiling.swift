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

  /// The folder a recording started from this calendar event belongs in. A rule
  /// whose folder was deleted never files anything.
  func autoFilingFolder(forEventID eventID: String) -> UUID? {
    guard let series = CalendarService.series(forEventID: eventID) else { return nil }
    guard let rule = autoFilingRule(forSeriesKey: series.externalIdentifier),
          rule.isEnabled, space(id: rule.folderID) != nil else { return nil }
    return rule.folderID
  }

  /// Adds or replaces the rule for one series. A folder can hold several series;
  /// each series points at one folder.
  @discardableResult
  func saveAutoFilingRule(folderID: UUID, series: CalendarEventSeries, title: String) -> Bool {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          space(id: folderID) != nil, !series.externalIdentifier.isEmpty else { return false }
    var candidate = autoFilingRules.filter { $0.seriesKey != series.externalIdentifier }
    candidate.insert(
      MeetingAutoFilingRule(
        folderID: folderID,
        seriesKey: series.externalIdentifier,
        calendarIdentifier: series.calendarIdentifier,
        title: title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? series.title : title,
        recurrenceSummary: series.recurrenceSummary
      ),
      at: 0
    )
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return false }
    autoFilingRules = candidate
    return true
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
          autoFilingRules.contains(where: { $0.id == id }) else { return false }
    let candidate = autoFilingRules.filter { $0.id != id }
    guard persistNow(candidate, forKey: StorageKey.autoFilingRules) else { return false }
    autoFilingRules = candidate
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
  /// series. If the event cannot be read, nothing is asked and nothing is saved.
  func prepareAutoFilingOffer(meetingID: UUID, folderID: UUID) {
    guard !isRestoring, currentTeamID == nil, isStoreWritable(),
          let meeting = meeting(id: meetingID),
          let eventID = meeting.calendarEventID,
          let folder = space(id: folderID),
          let series = CalendarService.series(forEventID: eventID),
          autoFilingRule(forSeriesKey: series.externalIdentifier) == nil else { return }
    let offer = AutoFilingOffer(
      meetingID: meetingID,
      folderID: folderID,
      folderName: folder.name,
      title: meeting.displayTitle,
      seriesKey: series.externalIdentifier,
      calendarIdentifier: series.calendarIdentifier,
      recurrenceSummary: series.recurrenceSummary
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
        isRecurring: offer.recurrenceSummary != nil,
        recurrenceSummary: offer.recurrenceSummary
      ),
      title: offer.title
    )
  }
}
