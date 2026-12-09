#if DEBUG
import SwiftUI

/// Compares the approved v1 symbol with the supplied Playful Assembly artwork
/// at the sizes named in the v2.2 register. Sizes are fixed points: a brand
/// mark is not a text glyph and does not scale with Dynamic Type.
struct BrandLabSymbolSection: View {
  @State private var inlineWidth: CGFloat = 26

  var body: some View {
    BrandLabSection(number: "01", title: "シンボル", status: "本番採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        HStack(alignment: .top, spacing: MemoraSpacing.lg) {
          artworkTile(title: "旧v1（比較基準）",
            note: "147:71 · 旧デザイン") {
            legacySymbol(width: 96)
          }
          artworkTile(title: "Playful Assembly",
            note: "100:96 · 本番採用") {
            playfulSymbol(width: 78)
          }
        }

        Divider()

        Text("本番のサイズ")
          .font(.headline)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 78), spacing: MemoraSpacing.md)],
          alignment: .leading, spacing: MemoraSpacing.md) {
          ForEach(BrandLabCatalog.symbolSizes, id: \.self) { width in
            sizeCell(width)
          }
        }

        Text("モノクロと小サイズ")
          .font(.headline)
        Text("16–20ptは実機で比較します。4色が接する箇所は、モノクロで分離しない場合があります。")
          .font(MemoraTypography.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 132), spacing: MemoraSpacing.md)],
          alignment: .leading, spacing: MemoraSpacing.md) {
          monoTile(assetName: "MemoraPlayfulSymbolInk", width: 18,
            background: Color.white, labelColor: .black, label: "インク 18pt")
          monoTile(assetName: "MemoraPlayfulSymbolIvory", width: 18,
            background: Color(white: 0.12), labelColor: .white, label: "アイボリー 18pt")
          monoTile(assetName: "MemoraPlayfulSymbolInk", width: 26,
            background: Color.white, labelColor: .black, label: "インク 26pt")
          monoTile(assetName: "MemoraPlayfulSymbolIvory", width: 26,
            background: Color(white: 0.12), labelColor: .white, label: "アイボリー 26pt")
        }

        Text("回答横の大きさ")
          .font(.headline)
        Picker("回答横の大きさ", selection: $inlineWidth) {
          ForEach(BrandLabCatalog.inlineSymbolSizes, id: \.self) { width in
            Text("\(Int(width))pt").tag(width)
          }
        }
        .pickerStyle(.segmented)

        HStack(spacing: MemoraSpacing.md) {
          playfulSymbol(width: inlineWidth)
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("回答の見出し")
              .font(.subheadline.weight(.semibold))
            Text("表示例 · 保存しません")
              .font(MemoraTypography.caption)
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

  private func legacySymbol(width: CGFloat) -> some View {
    Image("MemoraLegacySymbol")
      .renderingMode(.template)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 71 / 147)
      .foregroundStyle(.primary)
      .accessibilityLabel("旧v1シンボル")
  }

  private func playfulSymbol(width: CGFloat) -> some View {
    Image("MemoraPlayfulSymbol")
      .renderingMode(.original)
      .resizable()
      .aspectRatio(contentMode: .fit)
      .frame(width: width, height: width * 96 / 100)
      .accessibilityLabel("Playful Assembly")
  }

  private func monoTile(assetName: String, width: CGFloat, background: Color,
    labelColor: Color, label: String) -> some View {
    HStack(spacing: MemoraSpacing.sm) {
      Image(assetName)
        .renderingMode(.original)
        .resizable()
        .aspectRatio(contentMode: .fit)
        .frame(width: width, height: width * 96 / 100)
        .frame(width: 48, height: 48)
      Text(label)
        .font(.caption.monospacedDigit())
        .foregroundStyle(labelColor)
      Spacer(minLength: 0)
    }
    .padding(.horizontal, MemoraSpacing.sm)
    .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
    .background(background, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 10, style: .continuous)
        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Playful Assembly、\(label)、モノクロ表示")
  }

  private func artworkTile<Artwork: View>(
    title: String,
    note: String,
    @ViewBuilder artwork: () -> Artwork
  ) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(title)
        .font(MemoraTypography.caption.weight(.semibold))
      artwork()
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .leading)
      Text(note)
        .font(MemoraTypography.caption)
        .foregroundStyle(.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func sizeCell(_ width: CGFloat) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      playfulSymbol(width: width)
        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
      Text("\(Int(width))pt")
        .font(.caption.monospacedDigit())
      Text(width == 26 ? "回答横" : width <= 20 ? "小サイズ" : "比較")
        .font(.caption2)
        .foregroundStyle(width == 26 ? AnyShapeStyle(MemoraPalette.warning) : AnyShapeStyle(.tertiary))
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
#endif
