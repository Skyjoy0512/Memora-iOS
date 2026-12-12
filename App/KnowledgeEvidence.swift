import Foundation

/// One original that supports a knowledge item. The excerpt, identifier and
/// times are checked against the stored original before the evidence is saved;
/// a value the model invented never becomes proof.
struct KnowledgeEvidence: Identifiable, Hashable, Codable, Sendable {
  var id = UUID()
  var sourceType: KnowledgeSourceType
  var sourceID: UUID
  var transcriptSegmentID: UUID?
  var audioStartTime: TimeInterval?
  var audioEndTime: TimeInterval?
  var page: Int?
  var excerpt: String
  /// The content fingerprint of the original when it was read.
  var sourceFingerprint: String?
  /// The revision identifier the extraction consumed.
  var sourceRevision: String?
  var recordedAt: Date?
  var extractionVersion: Int

  /// True only when every field is internally consistent. Resolution against
  /// the stored original happens in `KnowledgeEvidenceValidator`.
  var isWellFormed: Bool {
    guard !excerpt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
          excerpt.count <= 4_000 else { return false }
    if let page, page < 1 { return false }
    if let audioStartTime {
      guard audioStartTime >= 0 else { return false }
      if let audioEndTime, audioEndTime < audioStartTime { return false }
    }
    if transcriptSegmentID != nil, sourceType != .meeting { return false }
    return true
  }
}

/// Checks that can be made without a stored original, kept apart from the
/// model so they can be exercised with fixed input.
enum KnowledgeEvidenceRule {
  /// Compares text without whitespace, so a model's line breaks or an inserted
  /// space do not invalidate a faithful quote while a paraphrase still fails.
  static func normalized(_ text: String) -> String {
    String(text.filter { !$0.isWhitespace })
  }

  /// The excerpt must occur in the original. A short excerpt is refused because
  /// it matches almost anything; the caller binds the segment for precision.
  static func excerptOccurs(_ excerpt: String, in original: String) -> Bool {
    excerptOccurs(excerpt, inNormalized: normalized(original))
  }

  /// The same check against a haystack that was already normalised once. A
  /// record with many candidates would otherwise re-normalise the whole
  /// transcript for every quote.
  static func excerptOccurs(_ excerpt: String, inNormalized original: String) -> Bool {
    let needle = normalized(excerpt)
    guard needle.count >= 4 else { return false }
    return original.localizedStandardContains(needle)
  }

  /// A quoted time must lie inside the recording and, when a segment is named,
  /// inside that segment (with a small tolerance for engine rounding).
  static func timeRangeIsValid(start: TimeInterval?, end: TimeInterval?,
                               segmentStart: TimeInterval?, segmentEnd: TimeInterval?,
                               duration: TimeInterval) -> Bool {
    guard let start else { return end == nil }
    guard start >= 0, start <= duration + 0.5 else { return false }
    if let end, end < start || end > duration + 0.5 { return false }
    if let segmentStart, let segmentEnd {
      let tolerance: TimeInterval = 1
      guard start >= segmentStart - tolerance, start <= segmentEnd + tolerance else { return false }
      if let end, end > segmentEnd + tolerance { return false }
    }
    return true
  }

  static func pageIsValid(_ page: Int?, pageCount: Int?) -> Bool {
    guard let page else { return true }
    guard page >= 1 else { return false }
    guard let pageCount else { return true }
    return page <= pageCount
  }
}
