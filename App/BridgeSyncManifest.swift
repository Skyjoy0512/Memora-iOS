import Foundation

/// Compact record of the last confirmed snapshot: item IDs and one-way item
/// hashes only, never record bodies. It lets the next sync send only changed
/// items. A missing item is treated as a policy-relevant removal so deletion
/// and privacy changes revoke the old mirror before rebuilding.
struct BridgeSyncManifest: Codable, Hashable, Sendable {
  var policyRevision: Int
  var generation: Int
  var digest: String
  var itemSignatures: [String: String]
  var savedAt: Date
}
