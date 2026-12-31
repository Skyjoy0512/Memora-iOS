#if DEBUG
import SwiftUI

/// Every picture as it looks in a note and on the folder colours, for
/// screenshots. Release builds never contain it.
struct SummaryViewGallery: View {
  var views: [SummaryView]

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: MemoraSpacing.section) {
        ForEach(Array(views.enumerated()), id: \.offset) { index, view in
          let tone = MemoraTone.folderCases[index % MemoraTone.folderCases.count]
          VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
            Text(view.title)
              .font(MemoraTypography.rowTitle)
            SummaryViewDrawing(view: view, tone: tone)
            VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
              SummaryViewDrawing(view: view, tone: tone, isCompact: SummaryViewPlacement.fitsCover(view))
                .frame(maxWidth: SummaryViewPlacement.fitsCover(view) ? 232 : .infinity, alignment: .leading)
            }
            .padding(MemoraSpacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            .memoraTone(tone)
          }
        }
      }
      .padding(MemoraSpacing.screen)
    }
    .background(MemoraPalette.background)
    .accessibilityIdentifier("summary.views.gallery")
  }
}
#endif
