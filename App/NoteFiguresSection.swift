import SwiftUI

/// 出てきた数と日: figures that were said, each one press away from the words.
struct NoteFiguresSection: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.colorScheme) private var colorScheme
  @Environment(\.dynamicTypeSize) private var typeSize
  var meetingID: UUID
  var figures: [SummaryView.Item]
  var tone: MemoraTone

  var body: some View {
    let ink = SummaryViewInk.page(tone, isDark: colorScheme == .dark)
    let columns = typeSize.isAccessibilitySize || figures.count == 1
      ? [GridItem(.flexible(), alignment: .top)]
      : [GridItem(.flexible(), spacing: MemoraSpacing.xl, alignment: .top), GridItem(.flexible(), alignment: .top)]
    LazyVGrid(columns: columns, spacing: 0) {
      ForEach(Array(figures.enumerated()), id: \.offset) { _, item in
        Button {
          guard let id = item.sourceSegmentID.flatMap(UUID.init(uuidString:)) else { return }
          model.openTranscript(of: meetingID, at: id)
        } label: {
          SummaryFigureRow(label: item.label ?? "", value: item.value ?? "", ink: ink)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("もとの発言を開きます")
      }
    }
  }
}
