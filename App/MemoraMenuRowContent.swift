import SwiftUI

/// Shared geometry of a menu row. The native row insets supply the remaining
/// vertical height, keeping one-line list rows at 68pt in the settings forms.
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
  }
}
