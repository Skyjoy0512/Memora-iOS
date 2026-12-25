#if DEBUG
import SwiftUI

/// Compares the monochrome symbol at the sizes and inks used by the product.
/// A brand mark is not a text glyph; sizes are fixed points.
struct BrandLabSymbolSection: View {
  @State private var inlineWidth: CGFloat = 28

  var body: some View {
    BrandLabSection(number: "01", title: "シンボル", status: "本番採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        HStack(alignment: .top, spacing: MemoraSpacing.lg) {
          artworkTile(title: "Black", note: "白背景 · #000000") {
            MemoraSymbol(width: 148, style: .black)
          }
          artworkTile(title: "White", note: "黒背景 · #FFFFFF") {
            MemoraSymbol(width: 148, style: .white)
              .padding(MemoraSpacing.md)
              .background(Color.black, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          }
        }

        Divider()

        Text("本番のサイズ")
          .font(MemoraTypography.rowTitle)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: MemoraSpacing.md)],
          alignment: .leading, spacing: MemoraSpacing.md) {
          ForEach(BrandLabCatalog.symbolSizes, id: \.self) { width in
            sizeCell(width)
          }
        }

        Text("回答横の大きさ")
          .font(MemoraTypography.rowTitle)
        Picker("回答横の大きさ", selection: $inlineWidth) {
          ForEach(BrandLabCatalog.inlineSymbolSizes, id: \.self) { width in
            Text("\(Int(width))pt").tag(width)
          }
        }
        .pickerStyle(.segmented)

        HStack(spacing: MemoraSpacing.md) {
          MemoraSymbol(width: inlineWidth, variant: .compact)
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("回答の見出し")
              .font(.subheadline.weight(.semibold))
            Text("表示例 · 保存しません")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }
        .padding(MemoraSpacing.md)
        .memoraCard(fill: MemoraPalette.elevated)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("回答横のシンボル表示例、\(Int(inlineWidth))ポイント")

        Text(BrandLabCatalog.symbolNote)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func artworkTile<Artwork: View>(title: String, note: String,
    @ViewBuilder artwork: () -> Artwork) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.metadata.weight(.semibold))
      artwork()
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
      Text(note)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func sizeCell(_ width: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      MemoraSymbol(width: width)
        .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
      Text("\(Int(width))pt")
        .font(MemoraTypography.metadata.monospacedDigit())
      Text(width <= 28 ? "最小〜回答横" : width <= 64 ? "ブランド表示" : "空状態・起動")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.tertiary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
#endif
