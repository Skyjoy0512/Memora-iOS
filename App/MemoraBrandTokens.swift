import SwiftUI

/// Measurements of the approved Memora symbol. The supplied artwork is the
/// source of truth; these values size it and keep its clear space proportional.
enum MemoraBrandTokens {
  static let symbolWidth: CGFloat = 147
  static let symbolHeight: CGFloat = 71
  /// The Ask AI empty-state mark is 30% smaller than the launch symbol.
  static let askAIEmptyStateSymbolWidth: CGFloat = symbolWidth * 0.7
  /// One inline size for every in-flow Ask AI mark (thinking and answers).
  static let inlineSymbolWidth: CGFloat = 30
  static let radius: CGFloat = 32
  static let strokeWidth: CGFloat = 7
  static let verticalLength: CGFloat = 32
  static let gap: CGFloat = 5
  static let minimumClearspace: CGFloat = 16
  static let standardClearspace: CGFloat = 32
  static let appIconSymbolOccupancy: CGFloat = 0.70
  static let wordmarkAspectRatio: CGFloat = 25.197191879218284 / 160

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }

  static func minimumClearspace(forWidth width: CGFloat) -> CGFloat {
    width * minimumClearspace / symbolWidth
  }

  static func standardClearspace(forWidth width: CGFloat) -> CGFloat {
    width * standardClearspace / symbolWidth
  }
}
