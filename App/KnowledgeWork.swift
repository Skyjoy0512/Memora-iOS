import Foundation

/// One piece of work for the knowledge queue. The pair, not just the id, is the
/// identity: a meeting and an imported source can never be confused even if a
/// fixture reuses a UUID.
struct KnowledgeWork: Hashable, Sendable {
  var sourceType: KnowledgeSourceType
  var sourceID: UUID
  var key: String { sourceType.rawValue + ":" + sourceID.uuidString }
}
