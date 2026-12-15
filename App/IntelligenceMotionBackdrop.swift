import SwiftUI

/// Full-screen page background with the B — Flow surface occupying only the
/// upper portion. The surface height is a fraction of the screen, so the GPU
/// never shades the chat region below the visual falloff.
struct IntelligenceMotionBackdrop: View {
  var controller: IntelligenceMotionController
  var activity: IntelligenceMotionActivity
  var isVisible = true

  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    GeometryReader { proxy in
      let appearance: IntelligenceMotionConfiguration.Appearance = colorScheme == .dark ? .dark : .light
      let scheme = controller.configuration.scheme(for: appearance)
      ZStack(alignment: .top) {
        MemoraPalette.background
        IntelligenceMotionView(controller: controller, isVisible: isVisible)
          .frame(width: proxy.size.width, height: max(1, proxy.size.height * scheme.verticalExtent))
      }
      .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
    }
    .ignoresSafeArea()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .onAppear { synchronize(activity) }
    .onChange(of: activity) { _, activity in synchronize(activity) }
    .onChange(of: reduceMotion) { _, reduced in synchronize(reduced ? .idle : activity) }
  }

  private func synchronize(_ value: IntelligenceMotionActivity) {
    if reduceMotion {
      controller.apply(.idle)
    } else {
      controller.apply(value)
    }
  }
}
