import Foundation

/// What a Level 2 extraction cost: the model, the size of the request and the
/// size of the reply. Stored with the job so a review can see how much a run
/// used without keeping the transcript or the answer.
struct KnowledgeLevel2Usage: Codable, Hashable, Sendable {
  var modelID: String
  var inputCharacters: Int
  var outputCharacters: Int
  var claimCount: Int
  var at: Date
}
