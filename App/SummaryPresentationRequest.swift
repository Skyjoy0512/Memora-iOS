import Foundation

/// How much guidance about scenes, the cover and pictures a request carries.
enum SummaryPresentationRequest: Sendable {
  /// Only the text, for models whose limit is small or unknown.
  case none
  /// The likely scenes and the pictures that suit them.
  case short
  /// Every scene and every picture.
  case full
}
