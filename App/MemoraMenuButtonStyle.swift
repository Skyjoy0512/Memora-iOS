import SwiftUI

struct MemoraMenuButtonStyle: ButtonStyle {
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .background(configuration.isPressed ? MemoraPalette.selection : .clear,
        in: RoundedRectangle(cornerRadius: MemoraRadius.small))
      .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1)
      .animation(reduceMotion ? nil
        : (configuration.isPressed ? MemoraMotion.press : MemoraMotion.release),
        value: configuration.isPressed)
  }
}
