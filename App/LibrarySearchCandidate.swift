import Foundation

/// One row's searchable text and folder references, built once per collection
/// change and matched off the main actor while the person types.
struct LibrarySearchCandidate: Sendable {
  var ref: LibraryEntryRef
  var text: String
  var folderIDs: [UUID]
}
