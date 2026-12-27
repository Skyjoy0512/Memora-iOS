import SwiftUI

/// A settings row's title and current value. At accessibility text sizes the
/// value wraps beneath the title instead of being squeezed or clipped.
struct SettingsValue: View {
  enum ValueRole {
    case secondary
    case body
    case metadata
  }

  @Environment(\.dynamicTypeSize) private var typeSize
  var title: String
  var value: String
  var icon: MemoraIcon
  var valueRole: ValueRole = .secondary

  var body: some View {
    Group {
      if typeSize.isAccessibilitySize {
        VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
          SettingsLabelContent(title: title, icon: icon)
          Text(value)
            .font(valueFont)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, MemoraIconMetrics.slot + MemoraSpacing.md)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
      } else {
        LabeledContent {
          Text(value)
            .font(valueFont)
            .foregroundStyle(MemoraPalette.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        } label: {
          SettingsLabelContent(title: title, icon: icon)
        }
      }
    }
    .memoraFormRow()
  }

  private var valueFont: Font {
    switch valueRole {
    case .secondary: MemoraTypography.secondary
    case .body: MemoraTypography.body
    case .metadata: MemoraTypography.metadata
    }
  }
}
