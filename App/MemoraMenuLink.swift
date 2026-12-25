import SwiftUI

/// A menu row that opens another screen: 20pt glyph in a 28pt slot, body title,
/// secondary value and the single 12pt trailing disclosure arrow. Native
/// NavigationLink outlines stay hidden so every screen uses the same arrow.
struct MemoraMenuLink<Label: View, Destination: View>: View {
  var dividerLeadingInset = MemoraIconMetrics.slot + MemoraSpacing.md
  @ViewBuilder var destination: () -> Destination
  @ViewBuilder var label: () -> Label

  var body: some View {
    NavigationLink {
      destination()
    } label: {
      MemoraMenuRowContent {
        label()
      }
    }
    .buttonStyle(.plain)
    .navigationLinkIndicatorVisibility(.hidden)
    .memoraRowSeparatorGuides(leadingInset: dividerLeadingInset)
  }
}
