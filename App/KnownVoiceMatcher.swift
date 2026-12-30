import Foundation

/// Finds which remembered voice each cluster of a record sounds like. It only
/// suggests: a name is never written into a record without the person's answer.
enum KnownVoiceMatcher {
  static func suggestions(_ profiles: [SpeakerProfile], result: SpeakerAnalysisResult, minimumSimilarity: Double,
                          minimumLead: Double, minimumSpeech: TimeInterval) -> [String: UUID] {
    let usable = profiles.filter {
      $0.isEnabled && $0.isValid && $0.embeddingModelID == result.modelID && $0.embeddingModelVersion == result.modelVersion
    }
    let scores = usable.map { profile in
      (profile.id, result.embeddings.compactMapValues { SpeakerEmbeddingMath.cosine(profile.embeddingData, $0) })
    }
    var found: [String: UUID] = [:]
    for cluster in result.embeddings.keys.sorted() {
      guard (result.eligibleSpeechDurations[cluster] ?? 0) >= minimumSpeech else { continue }
      let ranked = scores.compactMap { id, score in score[cluster].map { (id, $0) } }.sorted { $0.1 > $1.1 }
      guard let best = ranked.first, best.1 >= minimumSimilarity,
            ranked.count < 2 || best.1 - ranked[1].1 >= minimumLead,
            // The same person cannot be two voices, so the next cluster must
            // sound clearly less like them.
            let own = scores.first(where: { $0.0 == best.0 })?.1,
            own.allSatisfy({ $0.key == cluster || best.1 - $0.value >= minimumLead }) else { continue }
      found[cluster] = best.0
    }
    return found
  }
}
