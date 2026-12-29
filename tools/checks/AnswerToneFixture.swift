import Foundation

// Sharing an answer only needs the colour of its record.
extension MemoraModel {
  func tone(for meeting: Meeting) -> MemoraTone { .suna }
}
