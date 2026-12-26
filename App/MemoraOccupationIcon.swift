import SwiftUI

/// 仕事・活動の16分類の絵。分類ごとに1つで、同じ絵を2回使わない。
struct MemoraOccupationIcon: View {
  /// `OccupationCategory.id`, for example `category.beauty`.
  var categoryID: String
  /// The category's stored icon, used only if a new category has no drawing yet.
  var fallback: MemoraIcon
  var size: CGFloat = 24

  private static let drawn: Set<String> = [
    "office", "it", "beauty", "medical", "care", "construction", "manufacturing", "retail",
    "hospitality", "logistics", "education", "primary", "creative", "professional", "study", "life",
  ]

  var body: some View {
    let name = categoryID.split(separator: ".").last.map(String.init) ?? categoryID
    Group {
      if Self.drawn.contains(name) {
        Image("OccupationIcons/\(name)")
          .renderingMode(.template)
          .resizable()
          .scaledToFit()
          .frame(width: size, height: size)
      } else {
        Image(icon: fallback, size: size)
      }
    }
    .foregroundStyle(MemoraPalette.textPrimary)
    .accessibilityHidden(true)
  }
}
