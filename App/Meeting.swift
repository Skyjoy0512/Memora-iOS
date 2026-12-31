import Foundation

struct Meeting: Identifiable, Hashable, Codable {
  var id: UUID
  var title: String
  var createdAt: Date
  /// The original recording date when an imported file knows it. Older records
  /// and new recordings leave this nil and use `createdAt`.
  var recordedAt: Date? = nil
  /// Last time the record's content or filing changed. Optional so existing
  /// records decode and fall back to createdAt without touching stored dates.
  var updatedAt: Date? = nil

  /// The content date used for folder activity and lists. Processing status
  /// ticks stay in transient updates and never write this field.
  var contentUpdatedAt: Date { updatedAt ?? createdAt }

  /// Never empty where a name is required, such as the system now-playing
  /// controls, without changing what is stored.
  var displayTitle: String {
    if !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return title }
    if let first = summary.split(separator: "\n", omittingEmptySubsequences: true).first,
       first.hasPrefix("# ") {
      let headline = first.dropFirst(2).trimmingCharacters(in: .whitespacesAndNewlines)
      if !headline.isEmpty { return headline }
    }
    return "無題のノート"
  }

  var duration: TimeInterval
  var source: MeetingSource
  var status: MeetingStatus
  var summary: String
  var keyPoints: [String]
  var decisions: [String]
  var openQuestions: [String]
  var transcript: [TranscriptSegment]
  var spaceID: UUID?
  /// Further folders that show this same recording. `spaceID` stays the
  /// original place; these are references, and the audio is never copied.
  var additionalSpaceIDs: [UUID]? = nil
  /// Set when the item was made inside a project, so the ordinary Library list
  /// leaves it to that project. Missing on older records means visible.
  var libraryVisibility: LibraryVisibility? = nil
  var audioURL: URL?
  /// Segment originals retained alongside the existing playable file.
  var originalAudioFileNames: [String] = []
  var recordingAudioManifest: RecordingAudioManifest? = nil
  var notes = ""
  var recordingMarkers: [RecordingMarker] = []
  var summaryUseCaseID: String? = nil
  var summaryVersions: [TemplateSummary] = []
  var activeSummaryVersionID: UUID? = nil
  var summaryInfographicJSON: String? = nil
  var privacy = RecordPrivacy()
  /// People tagged on this recording.
  var participantIDs: [UUID]? = nil
  /// File names of the photos attached to the record, inside the media folder.
  var photoFileNames: [String]? = nil
  /// The calendar event the recording was started from, when it was.
  var calendarEventID: String? = nil
  /// The recurring series that event belonged to. Shared by every occurrence,
  /// unlike `calendarEventID`, so earlier meetings of one series are found even
  /// after the calendar reissues an occurrence identifier.
  var calendarSeriesID: String? = nil
  /// The earlier note this one carries on from, found from what was said or
  /// confirmed by the person. A shared calendar series needs no such link.
  var continuesMeetingID: UUID? = nil
  /// Notes the person said this one does not carry on from. Never asked again.
  var refusedContinuationIDs: [UUID]? = nil
  /// Photos older records held inline, kept until they are written to files.
  /// Decoding never writes to the app's folders, so reading a backup is free of
  /// side effects; `materializeLegacyPhotos()` does the writing afterwards.
  var legacyPhotoData: [Data]? = nil
  /// The audio reference exactly as it was stored, before it was turned into a
  /// URL. A backup checks this raw value, so an unsafe reference is refused
  /// instead of quietly resolving to nil.
  var rawAudioReference: String? = nil
}

extension Meeting {
  private enum CodingKeys: String, CodingKey {
    case id
    case title
    case createdAt
    case recordedAt
    case updatedAt
    case duration
    case source
    case status
    case summary
    case keyPoints
    case decisions
    case openQuestions
    case transcript
    case spaceID
    case additionalSpaceIDs
    case libraryVisibility
    case audioURL
    case originalAudioFileNames
    case recordingAudioManifest
    case notes
    case recordingMarkers
    case summaryUseCaseID, summaryVersions, activeSummaryVersionID
    case summaryInfographicJSON
    case privacy
    case participantIDs
    case photoFileNames
    case calendarEventID
    case calendarSeriesID
    case continuesMeetingID
    case refusedContinuationIDs
    /// Legacy: photos used to be stored inline in the record.
    case photoData
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.container(keyedBy: CodingKeys.self)
    id = try container.decode(UUID.self, forKey: .id)
    title = try container.decode(String.self, forKey: .title)
    createdAt = try container.decode(Date.self, forKey: .createdAt)
    recordedAt = try container.decodeIfPresent(Date.self, forKey: .recordedAt)
    updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
    duration = try container.decode(TimeInterval.self, forKey: .duration)
    source = try container.decode(MeetingSource.self, forKey: .source)
    status = try container.decode(MeetingStatus.self, forKey: .status)
    summary = try container.decode(String.self, forKey: .summary)
    keyPoints = try container.decode([String].self, forKey: .keyPoints)
    decisions = try container.decode([String].self, forKey: .decisions)
    openQuestions = try container.decode([String].self, forKey: .openQuestions)
    transcript = try container.decode([TranscriptSegment].self, forKey: .transcript)
    spaceID = try container.decodeIfPresent(UUID.self, forKey: .spaceID)
    additionalSpaceIDs = try container.decodeIfPresent([UUID].self, forKey: .additionalSpaceIDs)
    libraryVisibility = try container.decodeIfPresent(LibraryVisibility.self, forKey: .libraryVisibility)
    originalAudioFileNames = try container.decodeIfPresent([String].self, forKey: .originalAudioFileNames) ?? []
    recordingAudioManifest = try container.decodeIfPresent(RecordingAudioManifest.self, forKey: .recordingAudioManifest)
    notes = try container.decodeIfPresent(String.self, forKey: .notes) ?? ""
    // An interrupted file may have no readable duration yet; do not discard
    // its marks just because that unknown duration is stored as zero.
    recordingMarkers = RecordingMarker.validated(
      try container.decodeIfPresent([RecordingMarker].self, forKey: .recordingMarkers) ?? [],
      duration: duration == 0 ? nil : duration)
    participantIDs = try container.decodeIfPresent([UUID].self, forKey: .participantIDs)
    calendarEventID = try container.decodeIfPresent(String.self, forKey: .calendarEventID)
    calendarSeriesID = try container.decodeIfPresent(String.self, forKey: .calendarSeriesID)
    continuesMeetingID = try? container.decodeIfPresent(UUID.self, forKey: .continuesMeetingID)
    refusedContinuationIDs = try? container.decodeIfPresent([UUID].self, forKey: .refusedContinuationIDs)
    summaryUseCaseID = try container.decodeIfPresent(String.self, forKey: .summaryUseCaseID)
    summaryVersions = try container.decodeIfPresent([TemplateSummary].self, forKey: .summaryVersions) ?? []
    activeSummaryVersionID = try container.decodeIfPresent(UUID.self, forKey: .activeSummaryVersionID)
    // A damaged optional diagram must never prevent recovery of the recording.
    summaryInfographicJSON = try? container.decodeIfPresent(String.self, forKey: .summaryInfographicJSON)
    privacy = try container.decodeIfPresent(RecordPrivacy.self, forKey: .privacy) ?? RecordPrivacy()

    // Photos moved out of the record and into the media folder. Older records
    // carry the bytes inline; they are kept for now and written out by
    // `materializeLegacyPhotos()` on the app's own records, never while a backup
    // is only being read.
    if let names = try container.decodeIfPresent([String].self, forKey: .photoFileNames) {
      photoFileNames = names.isEmpty ? nil : names
      legacyPhotoData = nil
    } else if let legacy = try container.decodeIfPresent([Data].self, forKey: .photoData), !legacy.isEmpty {
      photoFileNames = nil
      legacyPhotoData = legacy
    } else {
      photoFileNames = nil
      legacyPhotoData = nil
    }

    // Stored as a path relative to the media folder since 2.x; older records
    // hold an absolute path, which is only kept when it resolves to a file the
    // app still manages. The raw value is kept so a backup can check it.
    rawAudioReference = try container.decodeIfPresent(String.self, forKey: .audioURL)
    if let stored = rawAudioReference {
      audioURL = MediaFiles.resolve(stored)
    } else {
      audioURL = nil
    }
  }

  func encode(to encoder: Encoder) throws {
    var container = encoder.container(keyedBy: CodingKeys.self)
    try container.encode(id, forKey: .id)
    try container.encode(title, forKey: .title)
    try container.encode(createdAt, forKey: .createdAt)
    try container.encodeIfPresent(recordedAt, forKey: .recordedAt)
    try container.encodeIfPresent(updatedAt, forKey: .updatedAt)
    try container.encode(duration, forKey: .duration)
    try container.encode(source, forKey: .source)
    try container.encode(status, forKey: .status)
    try container.encode(summary, forKey: .summary)
    try container.encode(keyPoints, forKey: .keyPoints)
    try container.encode(decisions, forKey: .decisions)
    try container.encode(openQuestions, forKey: .openQuestions)
    try container.encode(transcript, forKey: .transcript)
    try container.encodeIfPresent(spaceID, forKey: .spaceID)
    if let additionalSpaceIDs, !additionalSpaceIDs.isEmpty {
      try container.encode(additionalSpaceIDs, forKey: .additionalSpaceIDs)
    }
    try container.encodeIfPresent(libraryVisibility, forKey: .libraryVisibility)
    if !originalAudioFileNames.isEmpty {
      try container.encode(originalAudioFileNames, forKey: .originalAudioFileNames)
    }
    try container.encodeIfPresent(recordingAudioManifest, forKey: .recordingAudioManifest)
    try container.encode(notes, forKey: .notes)
    if !recordingMarkers.isEmpty { try container.encode(recordingMarkers, forKey: .recordingMarkers) }
    try container.encodeIfPresent(participantIDs, forKey: .participantIDs)
    try container.encodeIfPresent(calendarEventID, forKey: .calendarEventID)
    try container.encodeIfPresent(calendarSeriesID, forKey: .calendarSeriesID)
    try container.encodeIfPresent(continuesMeetingID, forKey: .continuesMeetingID)
    try container.encodeIfPresent(refusedContinuationIDs, forKey: .refusedContinuationIDs)
    try container.encodeIfPresent(summaryUseCaseID, forKey: .summaryUseCaseID)
    if !summaryVersions.isEmpty { try container.encode(summaryVersions, forKey: .summaryVersions) }
    try container.encodeIfPresent(activeSummaryVersionID, forKey: .activeSummaryVersionID)
    try container.encodeIfPresent(summaryInfographicJSON, forKey: .summaryInfographicJSON)
    try container.encode(privacy, forKey: .privacy)

    // A record still waiting to have its inline photos written keeps the bytes,
    // so a save in between does not drop them. Once they are files, the names
    // are what is stored.
    if let photoFileNames {
      try container.encodeIfPresent(photoFileNames, forKey: .photoFileNames)
    } else if let legacy = legacyPhotoData, !legacy.isEmpty {
      try container.encode(legacy, forKey: .photoData)
    }

    if let audioURL, let reference = MediaFiles.reference(for: audioURL) {
      try container.encode(reference, forKey: .audioURL)
    } else if let rawAudioReference {
      // A temporarily missing file must not lose its reference on a notes edit.
      // Explicit audio removal clears both the resolved and stored references.
      try container.encode(rawAudioReference, forKey: .audioURL)
    }
  }
}

extension Meeting {
  /// Writes photos that an older record held inline and turns them into file
  /// names. Called on the app's own records after loading, never during a decode.
  /// Returns false when a photo could not be written: the original bytes are all
  /// kept and any files just written are removed, so a retry neither loses the
  /// photo nor leaves a duplicate behind. A later save stores the bytes again.
  @discardableResult
  mutating func materializeLegacyPhotos() -> Bool {
    guard let legacy = legacyPhotoData, !legacy.isEmpty else { return true }

    var names: [String] = []
    for data in legacy {
      guard let name = MediaFiles.writePhoto(data) else {
        for written in names {
          MediaFiles.deletePhoto(written)
        }
        return false
      }
      names.append(name)
    }
    photoFileNames = names.isEmpty ? nil : names
    legacyPhotoData = nil
    return true
  }
}

extension Meeting {
  /// True when the engine identified at least one speaker. Engines that cannot
  /// separate speakers leave every segment uncertain, so the transcript reads as
  /// continuous text instead of a back-and-forth.
  var hasSpeakerSeparation: Bool {
    transcript.contains { $0.speakerIsCertain }
  }

  /// The summary as one plain passage for cards, rows and VoiceOver. A
  /// generated document gives its overview without markdown markers; a plain
  /// summary is returned as written.
  var summaryPreview: String {
    SummaryPreviewCache.preview(for: id, summary: summary) { summary in
      MarkdownBlockParser.hasBlockStructure(summary)
        ? MarkdownBlockParser.overview(of: summary)
        : summary
    }
  }

  /// The preview cut to what a card or row can show in its few lines, so a
  /// long summary is not laid out in full only to be truncated.
  var shortSummaryPreview: String {
    let preview = summaryPreview
    return preview.count > 240 ? String(preview.prefix(240)) : preview
  }
}

extension Meeting {
  /// True only when the recording was started inside a project.
  var isProjectOnlyInLibrary: Bool { LibraryVisibility.restored(from: libraryVisibility) == .projectOnly }
}


extension Meeting {
  /// The date the recording was made. Imported audio can keep the original
  /// file date; older records fall back to their stored creation date.
  var recordingDate: Date { recordedAt ?? createdAt }

  /// The title without a date prefix, used where the person edits or reads the
  /// name itself (open note, accessibility labels, rename).
  var editableBaseTitle: String {
    if let parsed = Self.splitDatedTitle(displayTitle) { return parsed.name }
    return displayTitle
  }

  /// The title to store after the name was edited. A date the title already
  /// carried stays with it, because it can be older than the recording date.
  func storedTitle(renamedTo value: String) -> String {
    let name = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, name != editableBaseTitle else { return displayTitle }
    guard Self.splitDatedTitle(displayTitle) != nil, Self.splitDatedTitle(name) == nil else { return name }
    return "\(dateTitleKey)_\(name)"
  }

  /// The list name: `yyyymmdd_name`, using the recording date. A name that
  /// already starts with a date keeps that date instead of showing two.
  var datedListTitle: String {
    let base = displayTitle
    if let parsed = Self.splitDatedTitle(base) {
      let date = Self.resolvedTitleDate(parsed, recordingDate: recordingDate)
      return "\(Self.dayKeyFormatter.string(from: date))_\(parsed.name)"
    }
    return "\(dateTitleKey)_\(base)"
  }

  /// `20261230`, matching both the list title prefix and date searches.
  var dateTitleKey: String {
    if let parsed = Self.splitDatedTitle(displayTitle) {
      return Self.dayKeyFormatter.string(from: Self.resolvedTitleDate(parsed, recordingDate: recordingDate))
    }
    return Self.dayKeyFormatter.string(from: recordingDate)
  }

  private struct DatedTitle {
    var year: Int?
    var month: Int
    var day: Int
    var name: String
  }

  private static func resolvedTitleDate(_ parsed: DatedTitle, recordingDate: Date) -> Date {
    let calendar = Calendar(identifier: .gregorian)
    if let year = parsed.year {
      return calendar.date(from: DateComponents(year: year, month: parsed.month, day: parsed.day)) ?? recordingDate
    }
    let recordingYear = calendar.component(.year, from: recordingDate)
    let sameYear = calendar.date(from: DateComponents(year: recordingYear, month: parsed.month, day: parsed.day))
    let startOfRecording = calendar.startOfDay(for: recordingDate)
    if let sameYear, sameYear <= startOfRecording { return sameYear }
    return calendar.date(from: DateComponents(year: recordingYear - 1, month: parsed.month, day: parsed.day)) ?? sameYear ?? recordingDate
  }

  /// Recognises common dates people already put in titles (`20261230_`,
  /// `2026-12-30 `, `2026/12/30_`, `2026年12月30日 `, `04-08_`). The suffix
  /// after the date is the base name.
  private static func splitDatedTitle(_ value: String) -> DatedTitle? {
    let patterns: [(pattern: String, year: Int?, month: Int, day: Int, name: Int)] = [
      (#"^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})[\s_・:-]+(.+)$"#, 1, 2, 3, 4),
      (#"^(\d{4})年(\d{1,2})月(\d{1,2})日[\s_・]*[:：]?\s*(.+)$"#, 1, 2, 3, 4),
      (#"^(\d{4})(\d{2})(\d{2})[\s_・:-]+(.+)$"#, 1, 2, 3, 4),
      // Without a year a title only counts as dated when it is written like a
      // date: `04-08_`, `12/3 `, `1230_`. `1-1 佐藤さん`, `3-5 年の計画` and
      // `10.5 インチ` are names.
      (#"^(\d{2})[-.](\d{2})[\s_]+(.+)$"#, 0, 1, 2, 3),
      (#"^(\d{1,2})/(\d{1,2})[\s_]+(.+)$"#, 0, 1, 2, 3),
      (#"^(\d{2})(\d{2})_+(.+)$"#, 0, 1, 2, 3)
    ]
    let ns = value as NSString
    let full = NSRange(location: 0, length: ns.length)
    for entry in patterns {
      guard let regex = try? NSRegularExpression(pattern: entry.pattern),
            let match = regex.firstMatch(in: value, range: full) else { continue }
      func group(_ index: Int) -> String? {
        guard index > 0, index < match.numberOfRanges else { return nil }
        let range = match.range(at: index)
        guard range.location != NSNotFound else { return nil }
        return ns.substring(with: range)
      }
      guard let monthText = group(entry.month), let dayText = group(entry.day),
            let month = Int(monthText), let day = Int(dayText),
            (1...12).contains(month), (1...31).contains(day),
            let rawName = group(entry.name) else { continue }
      let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !name.isEmpty else { continue }
      let year = (entry.year ?? 0) > 0 ? group(entry.year ?? 0).flatMap(Int.init) : nil
      if let year, !(1900...2200).contains(year) { continue }
      return DatedTitle(year: year, month: month, day: day, name: name)
    }
    return nil
  }

  private static let dayKeyFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.calendar = Calendar(identifier: .gregorian)
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyyMMdd"
    return formatter
  }()
}
