import SwiftUI

/// The light 48pt button under a waiting drawing. The label owns the surface,
/// so the whole capsule stays tappable. Reduce Motion keeps the press scale off.
struct MinutesWhiteButtonStyle: ButtonStyle {
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraInk) private var ink

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.rowTitle)
      .multilineTextAlignment(.center)
      .frame(maxWidth: .infinity, minHeight: 48)
      .foregroundStyle(MemoraPalette.textPrimary)
      .background(ink == nil ? AnyShapeStyle(MemoraPalette.card) : AnyShapeStyle(.memoraChip), in: Capsule())
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.955 : 1)
      .animation(reduceMotion ? nil
        : (configuration.isPressed ? MemoraMotion.press : MemoraMotion.release),
        value: configuration.isPressed)
  }
}
