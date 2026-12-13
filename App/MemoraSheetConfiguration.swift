import SwiftUI

/// The shared native bottom-sheet configuration. The system owns the dim,
/// drag, detent snapping, keyboard and dismissal; screens only choose the
/// detents and the surface they draw.
struct MemoraSheetConfiguration {
  var detents: Set<PresentationDetent>
  var cornerRadius: CGFloat = 16
  var showsDragIndicator = true
  var background: Color = MemoraPalette.card
}

extension View {
  func memoraSheet(_ configuration: MemoraSheetConfiguration) -> some View {
    presentationDetents(configuration.detents)
      .presentationDragIndicator(configuration.showsDragIndicator ? .visible : .hidden)
      .presentationCornerRadius(configuration.cornerRadius)
      .presentationBackground(configuration.background)
  }
}
