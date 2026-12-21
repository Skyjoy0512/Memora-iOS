import Foundation

/// Identity for one folder search evaluation. The folder and collection
/// revisions are part of the identity so a move, edit or permission change
/// cannot adopt an older result.
struct FolderSearchRequest: Hashable {
  var query: String
  var sourceRequest: SourceSearchRequest
  var revision: Int
  var mediaRevision: Int
  var folderID: UUID
}
