import SwiftUI

/// Lowers the frost with the composer so the readable area grows when the tab
/// row has left. The frost height itself stays 140 pt, with its lower part
/// moving offscreen.
struct RootTabCollapsingFrost: View {
  var state: RootTabScrollState

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    RootTabFrost()
      .frame(height: 140)
      .offset(y: state.displayProgress(reduceMotion: reduceMotion) * RootTabBar.layoutHeight)
      .allowsHitTesting(false)
      .ignoresSafeArea(edges: .bottom)
      .accessibilityHidden(true)
  }
}
