#if DEBUG
import SwiftUI

/// Shared heading for each lab chapter. The number keeps the screen readable
/// when it is captured in review notes.
struct BrandLabSection<Content: View>: View {
  var number: String
  var title: String
  var status: String
  var emphasis: BrandLabStatusPill.Emphasis = .candidate
  @ViewBuilder var content: () -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(number)
          .font(MemoraTypography.metadata.monospacedDigit())
          .foregroundStyle(.tertiary)
        Text(title)
          .font(MemoraTypography.sectionHeading)
        Spacer(minLength: MemoraSpacing.sm)
        BrandLabStatusPill(text: status, emphasis: emphasis)
      }
      content()
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
#endif
