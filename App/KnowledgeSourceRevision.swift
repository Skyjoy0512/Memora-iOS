import Foundation

/// A stable revision for an original. The revision covers what extraction read
/// and deliberately excludes the folder it is filed in, its title and the time
/// it was last moved: those changes do not alter the knowledge inside it. A
/// transcript edit, a summary edit or a replaced document does.
enum KnowledgeSourceRevision {
  static func meeting(_ meeting: Meeting) -> String {
    digest(parts(for: meeting))
  }

  /// The components of a meeting revision, kept separate so the digest can run
  /// off the main actor. Building these costs a copy of the text; hashing it is
  /// the expensive part.
  static func parts(for meeting: Meeting) -> [String] {
    var parts: [String] = ["meeting", meeting.id.uuidString]
    parts.append(meeting.summary)
    parts.append(meeting.notes)
    parts.append(contentsOf: meeting.decisions)
    parts.append(contentsOf: meeting.openQuestions)
    parts.append(contentsOf: meeting.keyPoints)
    for segment in meeting.transcript.sorted(by: { $0.timestamp < $1.timestamp }) {
      parts.append(segment.id.uuidString)
      parts.append(segment.speaker)
      parts.append(segment.speakerID ?? "")
      parts.append(String(segment.timestamp))
      parts.append(String(segment.endTime ?? -1))
      parts.append(segment.text)
    }
    if let knowledge = meeting.summaryVersions
      .first(where: { $0.id == meeting.activeSummaryVersionID })?.knowledge {
      parts.append(encodedKnowledge(knowledge))
    }
    return parts
  }

  /// `JSONEncoder` does not guarantee key order, and the order differs between
  /// launches. Hashing its raw output made a stored revision stop matching the
  /// same record after a restart, so a job looked stale. Sorting the keys makes
  /// the revision stable without changing which fields it covers.
  static func encodedKnowledge(_ knowledge: SummaryKnowledge) -> String {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    return String(data: (try? encoder.encode(knowledge)) ?? Data(), encoding: .utf8) ?? ""
  }

  /// A document's revision is its stored body, slides and page history.
  static func document(_ document: MemoraDocument) -> String {
    var parts: [String] = ["document", document.id.uuidString, document.title, document.markdown]
    for slide in document.slides {
      parts.append(slide.id.uuidString)
      parts.append(slide.title)
      parts.append(contentsOf: slide.bullets)
      parts.append(slide.notes)
    }
    for revision in document.pageRevisions ?? [] {
      parts.append(revision.title)
      parts.append(revision.markdown)
    }
    return digest(parts)
  }

  /// A source is read through its extracted text reference and fingerprint, so
  /// a re-fetch or a replaced original changes the revision while a folder move
  /// does not. Its summary is part of the revision too: the summary supplies
  /// the structured facts extraction reads, and a summary arriving after a
  /// skipped extraction must produce a new request.
  static func source(_ source: ProjectSource) -> String {
    var parts = [
      "source", source.id.uuidString, source.kind.rawValue,
      source.contentFingerprint ?? "", source.extractedTextReference ?? "",
      String(source.pageCount ?? -1), source.summary ?? ""
    ]
    if let knowledge = source.summaryKnowledge {
      parts.append(encodedKnowledge(knowledge))
    }
    return digest(parts)
  }

  static func digest(_ parts: [String]) -> String {
    KnowledgeHash.digest(parts)
  }
}
