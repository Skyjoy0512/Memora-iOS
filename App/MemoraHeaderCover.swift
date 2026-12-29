import SwiftUI

/// Covers the page as it scrolls under a hand-built header, so the title and
/// controls stay readable. It is the plain page colour and ends in a short fade
/// just below the header, so no edge shows while at rest.
struct MemoraHeaderCover: View {
  private let fade: CGFloat = MemoraSpacing.sm

  var body: some View {
    VStack(spacing: 0) {
      MemoraPalette.background
      LinearGradient(
        colors: [MemoraPalette.background, MemoraPalette.background.opacity(0)],
        startPoint: .top, endPoint: .bottom
      )
      .frame(height: fade)
    }
    .padding(.bottom, -fade)
    .ignoresSafeArea(edges: .top)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }
}
