import SwiftUI

/// Content actions use solid or quiet surfaces; floating chrome keeps native glass.
struct MemoraButtonStyle: ButtonStyle {
  enum Emphasis { case primary, secondary }
  var emphasis: Emphasis = .primary
  /// 52 at the bottom of a screen or under a drawing, 44 inside a card. A
  /// single action fills the available width and centres its label.
  var height: CGFloat = 52
  /// Small choice chips and trailing row actions keep their own width.
  var fillsWidth = true
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.rowTitle)
      .multilineTextAlignment(.center)
      .padding(.horizontal, MemoraSpacing.xl)
      .padding(.vertical, MemoraSpacing.sm)
      .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: height)
      .foregroundStyle(emphasis == .primary ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
      .background(emphasis == .primary ? AnyShapeStyle(MemoraPalette.action) : AnyShapeStyle(.memoraChip), in: Capsule())
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.955 : 1)
      .animation(configuration.isPressed || reduceMotion ? MemoraMotion.press : MemoraMotion.release, value: configuration.isPressed)
  }
}
