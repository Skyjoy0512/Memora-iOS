import SwiftUI

struct MemoraForm<Content: View>: View {
  @ViewBuilder var content: () -> Content

  var body: some View {
    Form {
      content()
        .listRowBackground(MemoraPalette.card)
        .listRowInsets(EdgeInsets(top: MemoraSpacing.md, leading: MemoraSpacing.lg,
          bottom: MemoraSpacing.md, trailing: MemoraSpacing.lg))
        .listRowSeparatorTint(MemoraPalette.border)
        .listSectionMargins(.horizontal, MemoraSpacing.lg)
    }
    .memoraGroupedList()
    .memoraAppear()
  }
}
