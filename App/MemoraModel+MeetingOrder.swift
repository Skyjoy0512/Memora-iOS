import Foundation

extension MemoraModel {
  /// Every record, newest first. The sort is kept until the collection changes,
  /// so opening Home does not sort the whole archive on each render. Screens
  /// that show a page of history also stop scanning once they have enough.
  var meetingsNewestFirst: [Meeting] {
    // Home rows do not show progress labels. Track only stored collection
    // changes and order-moving transient updates, so a progress tick is not a
    // Home invalidation. A cache miss reads `meetings` and observes it as usual.
    access(keyPath: \.collectionSearchRevision)
    if let cached = meetingOrderCache.cachedNewestFirst() { return cached }
    return meetingOrderCache.newestFirst(from: meetings)
  }
}
