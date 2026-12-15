import SwiftUI

/// The hand-off from the system launch screen. The app root is already mounted
/// underneath; this overlay only lets the approved mark play once, then fades.
/// It never waits for the animation's full loop and never receives touches.
struct MemoraLaunchView: View {
  /// DEBUG screenshot hook: keep the overlay visible so the timeline can be
  /// captured without racing the first frame. Production always fades.
  var holdsForPreview = false
  var previewTime: TimeInterval? = nil
  var onFadeStart: () -> Void = {}
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var isVisible = true

  var body: some View {
    MemoraSplashView(previewTime: previewTime)
      .opacity(isVisible ? 1 : 0)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
      .task {
        guard !holdsForPreview else { return }
        // The bars are visible by 1.07 s; fade while the second bar finishes
        // growing instead of holding the first screen for the whole 2 s loop.
        try? await Task.sleep(for: .seconds(reduceMotion ? 0.45 : 1.12))
        onFadeStart()
        if reduceMotion {
          isVisible = false
        } else {
          withAnimation(.easeOut(duration: 0.34)) { isVisible = false }
        }
      }
  }
}
