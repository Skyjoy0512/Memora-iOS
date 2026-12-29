import SwiftUI

extension View {
  /// Frosts the content behind the bottom floating search field and leaves
  /// enough scroll margin that the last row can move fully above it.
  func memoraFloatingSearchChrome() -> some View {
    modifier(MemoraFloatingSearchChrome())
  }
}

private struct MemoraFloatingSearchChrome: ViewModifier {
  func body(content: Content) -> some View {
    content
      .contentMargins(.bottom, MemoraSpacing.section * 6, for: .scrollContent)
      .overlay(alignment: .bottom) {
        RootTabFrost()
          .frame(height: 152)
          .ignoresSafeArea(edges: .bottom)
          .allowsHitTesting(false)
          .accessibilityHidden(true)
      }
  }
}
