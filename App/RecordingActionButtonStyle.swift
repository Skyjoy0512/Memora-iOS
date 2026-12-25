import SwiftUI

/// Recording actions: one solid primary and one quiet outlined stop/pause.
/// Keeps the 44 pt target while matching the mock's 52 pt pill height.
struct RecordingActionButtonStyle: ButtonStyle {
  enum Emphasis {
    case primary
    case secondary
  }

  var emphasis: Emphasis = .primary
  @Environment(\.isEnabled) private var isEnabled
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(MemoraTypography.body.weight(.medium))
      .multilineTextAlignment(.center)
      .padding(.horizontal, MemoraSpacing.xl)
      .frame(maxWidth: .infinity, minHeight: MemoraSpacing.rowMinHeight)
      .foregroundStyle(emphasis == .primary ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
      .background {
        if emphasis == .primary {
          Capsule().fill(MemoraPalette.action)
        } else {
          Capsule()
            .fill(MemoraPalette.card)
            .overlay(Capsule().strokeBorder(MemoraPalette.border, lineWidth: 1))
        }
      }
      .contentShape(Capsule())
      .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.72 : 1)
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
      .animation(reduceMotion ? nil : MemoraMotion.press, value: configuration.isPressed)
  }
}
