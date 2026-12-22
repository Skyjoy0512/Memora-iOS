import Foundation

extension Array where Element == LibraryEntryRef {
  /// Merges already-ordered local matches with the newly arrived source-text
  /// or OCR matches instead of sorting the whole result a second time.
  func mergedNewestFirst(with additions: [LibraryEntryRef]) -> [LibraryEntryRef] {
    guard !additions.isEmpty else { return self }
    let extra = Set(additions).sorted(by: LibraryEntryRef.newestFirst)
    var merged: [LibraryEntryRef] = []
    merged.reserveCapacity(count + extra.count)
    var left = 0
    var right = 0
    while left < count, right < extra.count {
      if self[left] == extra[right] {
        merged.append(self[left])
        left += 1
        right += 1
      } else if LibraryEntryRef.newestFirst(self[left], extra[right]) {
        merged.append(self[left])
        left += 1
      } else {
        merged.append(extra[right])
        right += 1
      }
    }
    if left < count { merged.append(contentsOf: self[left...]) }
    if right < extra.count { merged.append(contentsOf: extra[right...]) }
    return merged
  }
}
