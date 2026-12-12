import SwiftUI

/// Measurements of the monochrome Memora symbol. The 428×160 source geometry
/// is fixed; these values keep its ratio, clear space and optical sizes.
enum MemoraBrandTokens {
  static let symbolWidth: CGFloat = 428
  static let symbolHeight: CGFloat = 160
  static let symbolAspectRatio: CGFloat = symbolWidth / symbolHeight
  /// Ask AI's empty state is a quiet, horizontal mark above the suggestions.
  static let askAIEmptyStateSymbolWidth: CGFloat = 104
  /// Beside an answer the mark stays subordinate to the text.
  static let inlineSymbolWidth: CGFloat = 28
  /// Launch and authentication use the mark, not a square app-icon plate.
  static let launchSymbolWidth: CGFloat = 140
  static let appIconSymbolOccupancy: CGFloat = 0.76
  static let wordmarkAspectRatio: CGFloat = 25.197191879218284 / 160

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }
}
