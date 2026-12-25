import SwiftUI

/// Menu row that navigates by value (settings topics, shared destinations).
struct MemoraMenuValueLink<Label: View, Value: Hashable>: View {
  var value: Value
  var dividerLeadingInset = MemoraIconMetrics.slot + MemoraSpacing.md
  @ViewBuilder var label: () -> Label

  var body: some View {
    NavigationLink(value: value) {
      MemoraMenuRowContent {
        label()
      }
    }
    .buttonStyle(.plain)
    .navigationLinkIndicatorVisibility(.hidden)
    .memoraRowSeparatorGuides(leadingInset: dividerLeadingInset)
  }
}
