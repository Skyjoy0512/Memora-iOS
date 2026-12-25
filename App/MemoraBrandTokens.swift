import SwiftUI

/// Measurements of the hand-drawn Memora mark. The full mark is for 65 points
/// and wider; the compact mark is heavier and serves everything smaller.
enum MemoraBrandTokens {
  static let symbolWidth: CGFloat = MemoraMarkPath.fullSize.width
  static let symbolHeight: CGFloat = MemoraMarkPath.fullSize.height
  static let symbolAspectRatio: CGFloat = symbolWidth / symbolHeight
  static let compactSymbolWidth: CGFloat = MemoraMarkPath.compactSize.width
  static let compactSymbolHeight: CGFloat = MemoraMarkPath.compactSize.height
  static let compactSymbolAspectRatio: CGFloat = compactSymbolWidth / compactSymbolHeight
  /// Ask AI's empty state is a quiet full mark above the suggestions.
  static let askAIEmptyStateSymbolWidth: CGFloat = 176
  /// Beside an answer and while thinking the compact mark stays subordinate to text.
  static let inlineSymbolWidth: CGFloat = 28
  /// Authentication uses the full mark, not a square app-icon plate.
  static let authSymbolWidth: CGFloat = 184
  static let calendarBadgeSymbolWidth: CGFloat = 40
  /// Compact mark width as a fraction of the 1024 app-icon board.
  static let appIconSymbolOccupancy: CGFloat = 0.68
  static let wordmarkAspectRatio: CGFloat = 82.440 / 438.120

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }

  static func compactHeight(forWidth width: CGFloat) -> CGFloat {
    width * compactSymbolHeight / compactSymbolWidth
  }
}
