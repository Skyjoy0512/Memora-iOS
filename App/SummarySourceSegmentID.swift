import CryptoKit
import Foundation

/// The stable id a source's passage gets when it is handed to the summarizer.
/// Extraction resolves a summary reference back to a passage by recomputing
/// these ids, so a reference that names no real passage never becomes evidence.
enum SummarySourceSegmentID {
  static func make(sourceID: UUID, index: Int) -> UUID {
    let digest = SHA256.hash(data: Data((sourceID.uuidString + ":" + String(index)).utf8))
    let hex = digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    let chars = Array(hex)
    return UUID(uuidString: [String(chars[0..<8]), String(chars[8..<12]), String(chars[12..<16]),
      String(chars[16..<20]), String(chars[20..<32])].joined(separator: "-"))!
  }
}
