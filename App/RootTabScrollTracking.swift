import SwiftUI

extension EnvironmentValues {
  @Entry var rootTabScrollState: RootTabScrollState? = nil
}

extension View {
  /// Observes a root surface's scroll view so downward scrolling collapses the
  /// footer gradually while upward scrolling restores it.
  func tracksRootTabScroll() -> some View {
    modifier(RootTabScrollTracking())
  }
}

private struct RootTabScrollTracking: ViewModifier {
  @Environment(\.rootTabScrollState) private var scrollState
  @State private var trackerID = UUID()

  func body(content: Content) -> some View {
    content
      .onAppear { scrollState?.setVisible(trackerID, true) }
      .onScrollPhaseChange { _, phase in
        let driven = phase == .tracking || phase == .interacting || phase == .decelerating
        scrollState?.setDriving(trackerID, driven)
      }
      .onScrollGeometryChange(for: Metrics.self) { geometry in
        let distance = geometry.contentOffset.y + geometry.contentInsets.top
        let maxOffset = RootTabScrollCollapse.maxDistance(
          contentHeight: geometry.contentSize.height,
          containerHeight: geometry.containerSize.height
        )
        return Metrics(distanceFromTop: distance, maxDistance: maxOffset)
      } action: { _, metrics in
        scrollState?.scrollChanged(id: trackerID, distanceFromTop: metrics.distanceFromTop,
          maxDistance: metrics.maxDistance)
      }
      .onDisappear {
        scrollState?.setVisible(trackerID, false)
      }
  }

  private struct Metrics: Equatable {
    var distanceFromTop: CGFloat
    var maxDistance: CGFloat
  }

}
