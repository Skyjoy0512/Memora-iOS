import SwiftUI

/// Recording actions: one solid primary and one quiet outlined pause/stop.
/// Keeps the 44 pt target while matching the mock's 52 pt pill height.
struct RecordingActionButtonStyle: ButtonStyle {
  enum Emphasis {
    case primary
    case secondary
  }

  var emphasis: Emphasis = .primary
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraInk) private var ink

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.rowTitle)
      .multilineTextAlignment(.center)
      .padding(.horizontal, MemoraSpacing.xl)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowMinHeight)
      .foregroundStyle(emphasis == .primary ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
      .background {
        if emphasis == .primary {
          Capsule().fill(MemoraPalette.action)
        } else {
          Capsule()
            .fill(ink == nil ? AnyShapeStyle(MemoraPalette.card) : AnyShapeStyle(Color.clear))
            .overlay(Capsule().strokeBorder(ink?.sub ?? MemoraPalette.border, lineWidth: 1))
        }
      }
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
      .animation(reduceMotion ? nil
        : (configuration.isPressed ? MemoraMotion.press : MemoraMotion.release),
        value: configuration.isPressed)
  }
}
