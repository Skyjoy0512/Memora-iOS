import SwiftUI

struct MeetingSummaryPosterCanvas: View {
  var content: MeetingSummaryPosterContent
  var tone: MemoraTone = .suna

  private static let margin: CGFloat = 36

  var body: some View {
    let band = tone.ink(isDark: false)
    VStack(alignment: .leading, spacing: 0) {
      VStack(alignment: .leading, spacing: 44) {
        Text(content.title)
          .font(.system(size: 38, weight: .medium))
        HStack(alignment: .bottom, spacing: MemoraSpacing.sm) {
          Text(content.date).font(.system(size: 16)).foregroundStyle(band.sub)
          Spacer()
          MemoraWordmark(width: 90, color: band.text)
        }
      }
      .foregroundStyle(band.text)
      .padding(Self.margin)
      .frame(maxWidth: .infinity, alignment: .leading)
      .background(band.surface)

      VStack(alignment: .leading, spacing: 22) {
        ForEach(content.sections) { section in
          MeetingSummaryPosterSectionView(section: section)
        }
        Text(content.hasOmissions
             ? "保存済み要約の一部を掲載しています。省略した項目・条件を含む全文は要約本文で確認できます。"
             : "保存済み要約から作成。全文は要約本文で確認できます。")
          .font(.system(size: 14)).lineSpacing(4).foregroundStyle(MemoraPalette.exportMuted)
      }
      .padding(Self.margin)
    }
    .frame(width: 720, alignment: .topLeading)
    .fixedSize(horizontal: false, vertical: true)
    .foregroundStyle(MemoraPalette.exportInk)
    .background(MemoraPalette.exportPaper)
    .environment(\.layoutDirection, .leftToRight)
    .environment(\.dynamicTypeSize, .large)
    .environment(\.colorScheme, .light)
  }
}
