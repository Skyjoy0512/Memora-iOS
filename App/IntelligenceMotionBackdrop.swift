import SwiftUI

/// Full-screen page background with the B — Flow surface occupying only the
/// lower portion, rising from behind the composer. The surface height is a
/// fraction of the space above the keyboard, so the GPU never shades the chat
/// region above the visual falloff.
struct IntelligenceMotionBackdrop: View {
  var controller: IntelligenceMotionController
  var activity: IntelligenceMotionActivity
  var isVisible = true

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    ZStack {
      MemoraPalette.background
        .ignoresSafeArea()
      flow
        .ignoresSafeArea(.container)
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear { synchronize(activity) }
    .onChange(of: activity) { _, activity in synchronize(activity) }
    .onChange(of: reduceMotion) { _, reduced in synchronize(reduced ? .idle : activity) }
  }

  private var flow: some View {
    GeometryReader { proxy in
      let appearance: IntelligenceMotionConfiguration.Appearance = colorScheme == .dark ? .dark : .light
      let scheme = controller.configuration.scheme(for: appearance)
      IntelligenceMotionView(controller: controller, isVisible: isVisible)
        .frame(width: proxy.size.width, height: max(1, proxy.size.height * scheme.verticalExtent))
        .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
    }
  }

  private func synchronize(_ value: IntelligenceMotionActivity) {
    if reduceMotion {
      controller.apply(.idle)
    } else {
      controller.apply(value)
    }
  }
}
