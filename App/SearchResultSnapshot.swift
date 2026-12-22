import Foundation

/// The rows and phase of one search request. The request travels with the rows
/// so a later query — even one equal to an older request — can never display a
/// different query's local results as its own.
struct SearchResultSnapshot<Request: Hashable, Entry> {
  var request: Request
  var refs: [LibraryEntryRef]
  var entries: [Entry]
  var isFinal: Bool
}
