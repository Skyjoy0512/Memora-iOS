import Foundation

/// Identity for one Home search evaluation, including the data revision and
/// workspace context so only a matching result is applied.
struct HomeSearchRequest: Hashable {
  var query: String
  var revision: Int
  var workspaceGeneration: UUID
  var currentTeamID: String?
  var isRestoring: Bool
  var isStoreProtected: Bool
}
