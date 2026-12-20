import Foundation

/// Responsive column count for the folder grid. Standard iPhone widths keep
/// two columns; wider containers gain columns up to six; accessibility text
/// sizes use one column so names and metadata have the full width.
enum FolderGridLayout {
  static let minimumCardWidth: CGFloat = 148
  static let maximumColumns = 6

  static func columnCount(containerWidth: CGFloat, isAccessibilitySize: Bool,
                          minimumCardWidth: CGFloat = minimumCardWidth,
                          spacing: CGFloat = 12) -> Int {
    guard !isAccessibilitySize else { return 1 }
    let width = max(0, containerWidth)
    let computed = Int((width + spacing) / (minimumCardWidth + spacing))
    return max(1, min(maximumColumns, computed))
  }
}
