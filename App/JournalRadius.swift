import CoreGraphics

/// Corners used by the journal screens that are not one of the shared card
/// roles: the day cards, the selected day surface and the month cells.
enum JournalRadius {
  static let dayCard: CGFloat = 20
  static let daySelection: CGFloat = 20
  static let monthCell: CGFloat = 16
  static let monthTile: CGFloat = 13
  static let tile: CGFloat = 12
  static let actionCapsule = 26.0
}
