import SwiftUI

/// Shared geometry of a menu row. The form's row inset plus the label's
/// shared rhythm keeps one-line rows at 52pt and title/detail rows at 68pt
/// (two-line or wrapped content grows with 12pt above and below).
struct MemoraMenuRowContent<Label: View>: View {
  @ViewBuilder var label: () -> Label

  var body: some View {
    HStack(spacing: MemoraSpacing.sm) {
      label()
        .frame(maxWidth: .infinity, alignment: .leading)
      MemoraDisclosureArrow()
    }
    .frame(minHeight: MemoraIconMetrics.touchTarget)
    .contentShape(Rectangle())
    .memoraFormRowSeparator()
  }
}
