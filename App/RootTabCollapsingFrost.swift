import SwiftUI

/// Lowers the frost with the composer so the readable area grows when the tab
/// row has left. The frost height itself stays 148 pt, with its lower part
/// moving offscreen.
struct RootTabCollapsingFrost: View {
  var state: RootTabScrollState
  var travel: CGFloat = RootTabBar.layoutHeight
  var lettingColorThrough = false

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    RootTabFrost(lettingColorThrough: lettingColorThrough)
      .frame(height: 148)
      .offset(y: state.displayProgress(reduceMotion: reduceMotion) * travel)
      .allowsHitTesting(false)
      .ignoresSafeArea(edges: .bottom)
      .accessibilityHidden(true)
  }
}
