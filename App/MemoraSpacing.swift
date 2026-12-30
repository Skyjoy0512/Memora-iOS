import SwiftUI

/// Native point values; the shared rhythm follows the official four-unit grid.
enum MemoraSpacing {
  static let xxs: CGFloat = 2
  static let xs: CGFloat = 4
  static let sm: CGFloat = 8
  static let md: CGFloat = 12
  static let lg: CGFloat = 16
  static let xl: CGFloat = 20
  static let xxl: CGFloat = 24
  static let section: CGFloat = 32
  static let group: CGFloat = 40
  static let page: CGFloat = 48
  static let screen = xl
  static let card = lg
  static let row = md
  static let touchTarget: CGFloat = 44
  /// Question pills have 22pt side padding, 18pt in the smaller follow-up form.
  static let questionInset: CGFloat = 22
  static let questionCompactInset: CGFloat = 18
  /// Shared list-row contract: one-line rows and rows with supporting text.
  static let rowMinHeight: CGFloat = 52
  static let rowDetailedHeight: CGFloat = 64
  /// Two-line MemoraForm rows keep a 68pt row with 4pt vertical insets.
  static let formDetailContentHeight: CGFloat = 60
  static let readingWidth: CGFloat = 680
  static let messageWidth: CGFloat = 420
}
