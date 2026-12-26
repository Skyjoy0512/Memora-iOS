import SwiftUI

/// A full-width white capsule on the gray page, used for quiet secondary
/// actions such as "やめる" on a setup screen.
struct SettingsWhiteButtonStyle: ButtonStyle {
  var height: CGFloat = 48
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.rowTitle)
      .multilineTextAlignment(.center)
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(minHeight: height)
      .foregroundStyle(MemoraPalette.textPrimary)
      .background(MemoraPalette.card, in: Capsule())
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.955 : 1)
      .animation(configuration.isPressed || reduceMotion ? MemoraMotion.press : MemoraMotion.release,
                 value: configuration.isPressed)
  }
}
