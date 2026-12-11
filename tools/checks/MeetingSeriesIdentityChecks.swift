import Foundation

/// A recurring meeting is filed by calendar series, not by its title. A changed
/// calendar identifier is only a candidate, and two rules that claim one series
/// make it ambiguous rather than picking one.
@main
struct MeetingSeriesIdentityChecks {
  static func main() throws {
    let folderA = UUID()
    let folderB = UUID()
    let series = MeetingSeriesIdentity(
      externalIdentifier: "series-1",
      calendarIdentifier: "calendar-work",
      title: "週次定例 12/1",
      recurrenceSummary: "毎週",
      isRecurring: true
    )

    let exact = rule(folderID: folderA, seriesKey: "series-1", calendar: "calendar-work",
                     title: "週次定例 11/24", recurrence: "毎週")
    precondition(MeetingSeriesResolver.resolve(series, in: [exact]) == .exact(exact))
    precondition(exact.fingerprint != nil)

    // The same identifier recorded for another calendar must not claim it.
    let otherCalendar = rule(folderID: folderA, seriesKey: "series-1", calendar: "calendar-personal",
                             title: "週次定例", recurrence: "毎週")
    precondition(MeetingSeriesResolver.resolve(series, in: [otherCalendar]) == .none,
                 "a rule from another calendar claimed an identifier")

    // Two rules with one identifier in different folders: never pick one.
    let duplicate = rule(folderID: folderB, seriesKey: "series-1", calendar: "calendar-work",
                         title: "週次定例", recurrence: "毎週")
    precondition(MeetingSeriesResolver.resolve(series, in: [exact, duplicate]) == .ambiguous)

    // The same folder twice is not ambiguous; it is still one destination.
    let sameFolder = rule(folderID: folderA, seriesKey: "series-1", calendar: "calendar-work",
                          title: "週次定例", recurrence: "毎週")
    precondition(MeetingSeriesResolver.resolve(series, in: [exact, sameFolder]) == .exact(exact))

    // A reissued identifier with the same calendar, title and recurrence is a
    // candidate for confirmation, not an automatic filing.
    let renamedIdentifier = rule(folderID: folderA, seriesKey: "series-old", calendar: "calendar-work",
                                 title: "週次定例 11/24", recurrence: "毎週")
    guard case .changedIdentity(let candidate) = MeetingSeriesResolver.resolve(series, in: [renamedIdentifier]) else {
      fatalError("a changed identifier was not reported as a candidate")
    }
    precondition(candidate.id == renamedIdentifier.id)

    // The title alone is not identity: a different recurrence is another series.
    let changedRecurrence = rule(folderID: folderA, seriesKey: "series-old", calendar: "calendar-work",
                                 title: "週次定例", recurrence: "隔週")
    precondition(MeetingSeriesResolver.resolve(series, in: [changedRecurrence]) == .none)

    // A one-off has no recurrence fingerprint.
    let oneOff = MeetingSeriesIdentity(externalIdentifier: "series-1", calendarIdentifier: "calendar-work",
                                       title: "キックオフ", recurrenceSummary: nil, isRecurring: false)
    precondition(oneOff.fingerprint == nil)
    precondition(MeetingSeriesResolver.resolve(oneOff, in: []) == .none)

    // Dates, numbers and punctuation do not make a new title key.
    precondition(MeetingSeriesKey.normalized("週次定例 12/1") == MeetingSeriesKey.normalized("週次定例 2026年12月8日"))
    precondition(MeetingSeriesKey.normalized("会議") == "会議")
    precondition(MeetingSeriesKey.normalized("会議").count < 3, "a generic title became usable identity")

    // Old rules keep their stored fields and decode without the new ones.
    let legacy = """
    {"id":"00000000-0000-0000-0000-000000000001","folderID":"00000000-0000-0000-0000-000000000002",
     "seriesKey":"series-1","title":"週次定例","isEnabled":true,"createdAt":0}
    """
    let decoded = try JSONDecoder().decode(MeetingAutoFilingRule.self, from: Data(legacy.utf8))
    precondition(decoded.calendarIdentifier == nil && decoded.isRecurring == nil && decoded.titleKey == nil)
    precondition(decoded.fingerprint == nil, "a legacy rule without evidence claimed a fingerprint")

    let encoded = try JSONEncoder().encode(exact)
    let restored = try JSONDecoder().decode(MeetingAutoFilingRule.self, from: encoded)
    precondition(restored == exact && restored.isRecurring == true)

    print("MeetingSeriesIdentityChecks: passed (exact series, calendar isolation, duplicate ambiguity, identifier change candidate, recurrence and legacy rules)")
  }

  private static func rule(folderID: UUID, seriesKey: String, calendar: String,
                           title: String, recurrence: String) -> MeetingAutoFilingRule {
    MeetingAutoFilingRule(
      folderID: folderID,
      seriesKey: seriesKey,
      calendarIdentifier: calendar,
      title: title,
      recurrenceSummary: recurrence,
      isRecurring: true
    )
  }
}
