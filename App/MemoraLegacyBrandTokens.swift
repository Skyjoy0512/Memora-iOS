import SwiftUI

/// Geometry of the previous v1 symbol. Only the DEBUG motion comparison uses it
/// now; production reads `MemoraBrandTokens` and the adopted artwork.
enum MemoraLegacyBrandTokens {
  static let symbolWidth: CGFloat = 147
  static let symbolHeight: CGFloat = 71
  static let radius: CGFloat = 32
  static let strokeWidth: CGFloat = 7
  static let verticalLength: CGFloat = 32
  static let gap: CGFloat = 5

  static func height(forWidth width: CGFloat) -> CGFloat {
    width * symbolHeight / symbolWidth
  }
}
