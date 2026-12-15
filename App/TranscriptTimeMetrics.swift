import CoreGraphics
import Foundation

/// Reserves one horizontal time column for every transcript row. A recording
/// that crosses an hour gets the wider column so `H:MM:SS` never wraps or
/// clips, while shorter recordings keep the compact leading measure.
enum TranscriptTimeMetrics {
  static let compactColumnWidth: CGFloat = 44
  static let extendedColumnWidth: CGFloat = 60

  static func usesExtendedColumn(duration: TimeInterval, segments: [TranscriptSegment]) -> Bool {
    duration >= 3_600 || segments.contains { segment in
      segment.timestamp >= 3_600 || (segment.endTime ?? 0) >= 3_600
    }
  }
}
