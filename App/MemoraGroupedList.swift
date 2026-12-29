import SwiftUI

extension View {
  /// Settings, forms and pickers: each section is one white card on the gray
  /// page, with its heading outside. Reading lists stay on `memoraPlainList`.
  func memoraGroupedList() -> some View {
    modifier(MemoraGroupedList())
  }
}

private struct MemoraGroupedList: ViewModifier {
  func body(content: Content) -> some View {
    content
      .listStyle(.insetGrouped)
      .scrollContentBackground(.hidden)
      .background(MemoraPalette.background)
      .contentMargins(.top, MemoraSpacing.sm, for: .scrollContent)
      .listSectionSpacing(MemoraTypography.headingSpaceAbove)
      .environment(\.defaultMinListRowHeight, MemoraSpacing.rowMinHeight)
      .headerProminence(.increased)
      .textCase(nil)
      .tint(MemoraPalette.textPrimary)
      .disclosureGroupStyle(MemoraDisclosureGroupStyle())
      .navigationBarTitleDisplayMode(.inline)
      .toolbarBackground(MemoraPalette.background, for: .navigationBar)
  }
}
