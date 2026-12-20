import SwiftUI

extension EnvironmentValues {
  @Entry var rootTabScrollState: RootTabScrollState? = nil
  @Entry var rootTabScrollIsActive = false
}

extension View {
  /// Observes a root surface's scroll view so downward scrolling collapses the
  /// tab row while upward scrolling or returning to the top restores it.
  func tracksRootTabScroll() -> some View {
    modifier(RootTabScrollTracking())
  }
}

private struct RootTabScrollTracking: ViewModifier {
  @Environment(\.rootTabScrollState) private var scrollState
  @Environment(\.rootTabScrollIsActive) private var isActive
  @State private var trackerID = UUID()

  func body(content: Content) -> some View {
    content
      .onScrollPhaseChange { _, phase in
        let driven = phase == .tracking || phase == .interacting || phase == .decelerating
        if isActive {
          scrollState?.setDriving(trackerID, driven)
        } else {
          scrollState?.setDriving(trackerID, false)
        }
      }
      .onScrollGeometryChange(for: Metrics.self) { geometry in
        let distance = geometry.contentOffset.y + geometry.contentInsets.top
        let maxOffset = max(0, geometry.contentSize.height + geometry.contentInsets.top
          + geometry.contentInsets.bottom - geometry.containerSize.height)
        return Metrics(distanceFromTop: distance, maxDistance: maxOffset, canScroll: maxOffset > 32)
      } action: { _, metrics in
        guard isActive else { return }
        scrollState?.scrollChanged(id: trackerID, distanceFromTop: metrics.distanceFromTop,
          maxDistance: metrics.maxDistance, canScroll: metrics.canScroll)
      }
      .onDisappear {
        if isActive { scrollState?.setDriving(trackerID, false) }
      }
  }

  private struct Metrics: Equatable {
    var distanceFromTop: CGFloat
    var maxDistance: CGFloat
    var canScroll: Bool
  }
}
