import Foundation

/// The fixture only encodes records; it never reads or writes media. This keeps
/// the host compile free of UIKit while matching the names `Meeting` uses.
enum MediaFiles {
  static func resolve(_ reference: String) -> URL? { nil }
  static func reference(for url: URL) -> String? { url.lastPathComponent }
  static func writePhoto(_ data: Data) -> String? { nil }
  static func deletePhoto(_ name: String) {}
}
