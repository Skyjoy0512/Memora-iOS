import Foundation

/// One Home row's precomputed searchable text and folder names. The snapshot
/// is rebuilt only when records or folder names change.
struct HomeSearchCandidate: Sendable {
  var id: UUID
  var text: String
  var folderNames: [String]
}
