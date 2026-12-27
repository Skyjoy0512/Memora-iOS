import SwiftUI

struct MemoraForm<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    Form {
      content()
        .background(MemoraFormCellStyler())
        .listRowInsets(EdgeInsets(top: MemoraSpacing.xs, leading: MemoraSpacing.lg,
          bottom: MemoraSpacing.xs, trailing: MemoraSpacing.lg))
        .listRowSeparatorTint(MemoraPalette.border)
        .listSectionMargins(.horizontal, MemoraSpacing.lg)
    }
    .memoraGroupedList()
    .memoraAppear()
  }
}


/// Form section headings keep the old vertical rhythm while aligning at the
/// 20pt page inset (cards stay at 16pt).
struct MemoraFormHeader<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    content()
      .listRowInsets(EdgeInsets(top: MemoraSpacing.md, leading: MemoraSpacing.xs,
        bottom: MemoraSpacing.md, trailing: MemoraSpacing.lg))
  }
}
