import SwiftUI

extension View {
  /// Native List separators align to the text leading edge and stop at the
  /// screen margin, matching MemoraRowDivider in custom scroll lists.
  func memoraRowSeparatorGuides(leadingInset: CGFloat) -> some View {
    alignmentGuide(.listRowSeparatorLeading) { dimensions in
      dimensions[.leading] + leadingInset
    }
    .alignmentGuide(.listRowSeparatorTrailing) { dimensions in
      dimensions[.trailing]
    }
  }
}
