import Foundation

extension MemoraModel {
  /// Every record, newest first. The sort is kept until the collection changes,
  /// so opening Home does not sort the whole archive on each render. Screens
  /// that show a page of history also stop scanning once they have enough.
  var meetingsNewestFirst: [Meeting] {
    if let sortedMeetingCache { return sortedMeetingCache }
    let sorted = meetings.sorted { $0.createdAt > $1.createdAt }
    sortedMeetingCache = sorted
    return sorted
  }
}
