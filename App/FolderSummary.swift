import Foundation

/// Counts and activity for one folder, derived once from the stored records.
struct FolderSummary: Equatable, Sendable {
  var meetingCount = 0
  var sourceCount = 0
  var documentCount = 0
  var childFolderCount = 0
  var latestActivity: Date?

  var isEmpty: Bool {
    meetingCount == 0 && sourceCount == 0 && documentCount == 0 && childFolderCount == 0
  }

  var countParts: [String] {
    var parts: [String] = []
    if meetingCount > 0 { parts.append("議事録 \(meetingCount)") }
    if sourceCount > 0 { parts.append("資料 \(sourceCount)") }
    if documentCount > 0 { parts.append("成果物 \(documentCount)") }
    if childFolderCount > 0 { parts.append("フォルダ \(childFolderCount)") }
    return parts
  }

  var countSummary: String {
    let parts = countParts
    return parts.isEmpty ? "空のフォルダ" : parts.joined(separator: " · ")
  }

  /// Grid cards wrap only between whole `label count` groups, never leaving a
  /// number orphaned at the start of the second line.
  var cardCountSummary: String {
    let parts = countParts.map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }
    return parts.isEmpty ? "空のフォルダ" : parts.joined(separator: " · ")
  }
}
