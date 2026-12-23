import SwiftUI

/// A settings row's title and current value. At accessibility text sizes the
/// value wraps beneath the title instead of being squeezed or clipped.
struct SettingsValue: View {
  @Environment(\.dynamicTypeSize) private var typeSize
  var title: String
  var value: String
  var icon: MemoraIcon

  var body: some View {
    if typeSize.isAccessibilitySize {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        SettingsLabel(title, icon: icon)
        Text(value)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
          .padding(.leading, MemoraIconMetrics.slot + MemoraSpacing.md)
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    } else {
      LabeledContent {
        Text(value)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .fixedSize(horizontal: false, vertical: true)
      } label: {
        SettingsLabel(title, icon: icon)
      }
    }
  }
}
