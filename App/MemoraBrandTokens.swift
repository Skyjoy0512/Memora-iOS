import SwiftUI

/// Measurements of the adopted Playful Assembly symbol. The supplied artwork is
/// the source of truth; these values size it and keep its clear space proportional.
enum MemoraBrandTokens {
  static let symbolWidth: CGFloat = 100
  static let symbolHeight: CGFloat = 96
  /// The Ask AI empty-state mark is a faint watermark above the suggestions.
  static let askAIEmptyStateSymbolWidth: CGFloat = 72
  /// The v2.2 register compares 24–28pt beside an answer; 26 is the adopted point.
  static let inlineSymbolWidth: CGFloat = 26
  static let appIconSymbolOccupancy: CGFloat = 0.66
  static let wordmarkAspectRatio: CGFloat = 25.197191879218284 / 160

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }
}
