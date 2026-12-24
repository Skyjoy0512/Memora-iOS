import Foundation

protocol SpeakerDiarizationService: Sendable {
  func analyze(_ url: URL) async throws -> SpeakerAnalysisResult
}

extension SpeakerDiarizationService {
  /// Runs the diarizer on each finalized recording part in order and maps the
  /// local clusters onto one persistent timeline. A matching voice embedding
  /// keeps its speaker number across parts; unmatched clusters continue the
  /// numbering instead of restarting at 1 for every file.
  func analyze(parts: [(url: URL, offset: TimeInterval)]) async throws -> SpeakerAnalysisResult {
    var combined: [SpeakerInterval] = []
    var canonicalEmbeddings: [String: [Float]] = [:]
    var eligible: [String: TimeInterval] = [:]
    var modelID = ""
    var modelVersion = ""
    var nextSpeaker = 1
    let matchingThreshold = 0.78

    func newSpeakerID() -> String {
      defer { nextSpeaker += 1 }
      return String(nextSpeaker)
    }

    for part in parts {
      try Task.checkCancellation()
      guard part.offset.isFinite, part.offset >= 0 else { throw SourceMediaFailure.invalidTemporaryFile }
      let result = try await analyze(part.url)
      try Task.checkCancellation()
      if modelID.isEmpty {
        modelID = result.modelID
        modelVersion = result.modelVersion
      }
      var mapping: [String: String] = [:]
      for (localID, vector) in result.embeddings.sorted(by: { $0.key < $1.key }) {
        var bestID: String?
        var bestScore = matchingThreshold
        for (candidateID, candidate) in canonicalEmbeddings.sorted(by: { $0.key < $1.key }) {
          guard let score = SpeakerEmbeddingMath.cosine(vector, candidate), score >= bestScore else { continue }
          bestScore = score
          bestID = candidateID
        }
        let canonical = bestID ?? newSpeakerID()
        mapping[localID] = canonical
        canonicalEmbeddings[canonical] = vector
      }
      let localIDs = Set(result.intervals.map(\.speakerID))
      for localID in localIDs.sorted() where mapping[localID] == nil {
        mapping[localID] = newSpeakerID()
      }
      for interval in result.intervals where interval.isValid {
        guard let canonical = mapping[interval.speakerID] else { continue }
        combined.append(SpeakerInterval(speakerID: canonical,
          start: interval.start + part.offset, end: interval.end + part.offset))
      }
      for (localID, duration) in result.eligibleSpeechDurations {
        guard let canonical = mapping[localID], duration.isFinite, duration > 0 else { continue }
        eligible[canonical, default: 0] += duration
      }
    }
    guard !combined.isEmpty else { throw SpeakerProcessingFailure.noSpeech }
    let ordered = combined.sorted { lhs, rhs in
      if lhs.start != rhs.start { return lhs.start < rhs.start }
      return lhs.end < rhs.end
    }
    return SpeakerAnalysisResult(intervals: ordered, embeddings: canonicalEmbeddings,
      modelID: modelID, modelVersion: modelVersion, eligibleSpeechDurations: eligible)
  }
}
