import SwiftUI

/// Measurements of the monochrome Memora marks. The 552×120 full mark and
/// 264×120 compact mark are fixed source geometries; these values keep their
/// ratios, clear space and optical sizes.
enum MemoraBrandTokens {
  static let symbolWidth: CGFloat = 552
  static let symbolHeight: CGFloat = 120
  static let symbolAspectRatio: CGFloat = symbolWidth / symbolHeight
  static let compactSymbolWidth: CGFloat = 264
  static let compactSymbolHeight: CGFloat = 120
  static let compactSymbolAspectRatio: CGFloat = compactSymbolWidth / compactSymbolHeight
  /// Ask AI's empty state is a quiet full mark above the suggestions.
  static let askAIEmptyStateSymbolWidth: CGFloat = 176
  /// Beside an answer and while thinking the compact mark stays subordinate to text.
  static let inlineSymbolWidth: CGFloat = 28
  /// Launch and authentication use the full mark, not a square app-icon plate.
  static let launchSymbolWidth: CGFloat = 184
  static let authSymbolWidth: CGFloat = 184
  static let calendarBadgeSymbolWidth: CGFloat = 40
  /// Compact mark width as a fraction of the 1024 app-icon board.
  static let appIconSymbolOccupancy: CGFloat = 0.60
  static let wordmarkAspectRatio: CGFloat = 25.197191879218284 / 160

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }

  static func compactHeight(forWidth width: CGFloat) -> CGFloat {
    width * compactSymbolHeight / compactSymbolWidth
  }
}
