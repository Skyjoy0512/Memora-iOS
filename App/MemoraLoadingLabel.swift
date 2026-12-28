import SwiftUI

/// A pen spinner beside the current loading message. The spinner is hidden
/// from VoiceOver so the row reads exactly the message the screen already had.
struct MemoraLoadingLabel: View {
  var label: String
  var size: CGFloat = 20
  var color: Color = MemoraPalette.textPrimary
  var immediate = false

  var body: some View {
    HStack(spacing: MemoraSpacing.sm) {
      MemoraSpinner(size: size, color: color, immediate: immediate)
        .accessibilityHidden(true)
      Text(label)
        .foregroundStyle(color)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(label))
  }
}
