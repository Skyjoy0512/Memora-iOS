import Foundation

/// Owns one view's search result plus the request it belongs to. Publishing a
/// newer query replaces the older snapshot, so returning to an earlier query
/// cannot show the intervening query's rows; display always asks for the
/// current request explicitly.
struct SearchResultState<Request: Hashable, Entry> {
  private(set) var snapshot: SearchResultSnapshot<Request, Entry>?

  func visible(for request: Request) -> SearchResultSnapshot<Request, Entry>? {
    guard let snapshot, snapshot.request == request else { return nil }
    return snapshot
  }

  mutating func clear() {
    guard snapshot != nil else { return }
    snapshot = nil
  }

  /// Publishes local matches only once per request; a repeated local phase
  /// keeps the already displayed array.
  @discardableResult
  mutating func publishLocal(request: Request, refs: [LibraryEntryRef], entries: [Entry]) -> Bool {
    if let snapshot, snapshot.request == request, !snapshot.isFinal { return false }
    snapshot = SearchResultSnapshot(request: request, refs: refs, entries: entries, isFinal: false)
    return true
  }

  /// Publishes the merged final rows. When the merge added no rows, only the
  /// phase changes and the existing entry array is kept. Returns false when
  /// the same final snapshot was already published.
  @discardableResult
  mutating func publishFinal(request: Request, refs: [LibraryEntryRef], entries: [Entry]) -> Bool {
    if var snapshot, snapshot.request == request, snapshot.refs == refs {
      guard !snapshot.isFinal else { return false }
      snapshot.isFinal = true
      self.snapshot = snapshot
      return true
    }
    snapshot = SearchResultSnapshot(request: request, refs: refs, entries: entries, isFinal: true)
    return true
  }
}
