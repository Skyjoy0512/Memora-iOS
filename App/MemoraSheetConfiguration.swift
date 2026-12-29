import SwiftUI

/// Shared native sheet configuration. The system owns the corner radius, dim,
/// drag and detent snapping; every sheet uses the canvas background.
struct MemoraSheetConfiguration {
  var detents: Set<PresentationDetent>
  var showsDragIndicator = true
  var background: Color = MemoraPalette.background
}

extension View {
  func memoraSheet(_ configuration: MemoraSheetConfiguration) -> some View {
    presentationDetents(configuration.detents)
      .presentationDragIndicator(configuration.showsDragIndicator ? .visible : .hidden)
      .presentationBackground(configuration.background)
      .disclosureGroupStyle(MemoraDisclosureGroupStyle())
  }
}
