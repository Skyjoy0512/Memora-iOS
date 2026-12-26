import SwiftUI

/// The light 48pt button under a waiting drawing. The label owns the surface,
/// so the whole capsule stays tappable. Reduce Motion keeps the press scale off.
struct MinutesWhiteButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.rowTitle)
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: 48)
      .foregroundStyle(MemoraPalette.textPrimary)
      .background(MemoraPalette.card, in: Capsule())
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.955 : 1)
      .animation(reduceMotion ? nil : MemoraMotion.press, value: configuration.isPressed)
  }
}
