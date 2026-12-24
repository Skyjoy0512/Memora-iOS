import Foundation

/// Read-only written-so-far summary. It is never stored, shared or used for
/// tasks; only the validated final result replaces the record's summary.
enum SummaryStreamingPreview {
  static let dataMarker = "<memora-data>"

  static func visible(_ raw: String) -> String {
    if let range = raw.range(of: dataMarker) {
      return String(raw[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
    // While the marker itself is arriving (for example "<memo"), hide that
    // incomplete suffix instead of briefly showing markup in the preview.
    let maxPrefix = min(dataMarker.count - 1, raw.count)
    if maxPrefix > 0 {
      for length in stride(from: maxPrefix, through: 1, by: -1) {
        if raw.hasSuffix(String(dataMarker.prefix(length))) {
          return String(raw.dropLast(length)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
      }
    }
    return raw.trimmingCharacters(in: .whitespacesAndNewlines)
  }
}
