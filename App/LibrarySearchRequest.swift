import Foundation

/// Identity for one Library search evaluation. The query and filters separate
/// input changes from data, media-index and source-fingerprint changes.
struct LibrarySearchRequest: Hashable {
  var query: String
  var sourceRequest: SourceSearchRequest
  var revision: Int
  var mediaRevision: Int
  var kindFilter: LibraryKindFilter
  var dateFilter: LibraryDateFilter
}
