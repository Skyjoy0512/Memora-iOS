import SwiftUI

/// The top of a connection or setup screen before it is set up: a drawing, a
/// heading and one short explanation. Once connected, the screen drops it.
struct MemoraSetupHeader: View {
  var illustration: MemoraIllustration
  var title: LocalizedStringKey
  var message: LocalizedStringKey

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(spacing: MemoraSpacing.md) {
      if !typeSize.isAccessibilitySize {
        MemoraLivingIllustration(illustration: illustration)
      }
      Text(title)
        .memoraDrawingTitle()
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      Text(message)
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .lineSpacing(MemoraSpacing.xs)
    }
    .multilineTextAlignment(.center)
    .fixedSize(horizontal: false, vertical: true)
    .frame(maxWidth: MemoraSpacing.messageWidth)
    .frame(maxWidth: .infinity)
    .padding(.vertical, MemoraSpacing.sm)
  }
}
