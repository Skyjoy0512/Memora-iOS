import SwiftUI

/// A brief hand-off from the system launch screen: the same symbol on the same
/// background, fading out as soon as the first frame is ready. It never waits
/// for a timer and never receives touches.
struct MemoraLaunchView: View {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isVisible = true

  var body: some View {
    ZStack {
      MemoraPalette.background
      MemoraSymbol(width: MemoraBrandTokens.launchSymbolWidth)
    }
    .ignoresSafeArea()
    .opacity(isVisible ? 1 : 0)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .task {
      await Task.yield()
      if reduceMotion {
        isVisible = false
      } else {
        withAnimation(.easeOut(duration: 0.32)) {
          isVisible = false
        }
      }
    }
  }
}
