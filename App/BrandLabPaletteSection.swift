#if DEBUG
import SwiftUI

/// Compares the neutral production palette with the previous v1 baseline.
/// Functional state colours remain visible beside the monochrome surfaces.
struct BrandLabPaletteSection: View {
  @State private var showsDark = false

  var body: some View {
    BrandLabSection(number: "03", title: "配色", status: "本番採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Picker("配色の表示", selection: $showsDark) {
          Text("ライト").tag(false)
          Text("ダーク").tag(true)
        }
        .pickerStyle(.segmented)

        paletteCard(BrandLabCatalog.paperPalette, swatches: showsDark
          ? BrandLabCatalog.paperPalette.dark : BrandLabCatalog.paperPalette.light)
        paletteCard(BrandLabCatalog.monochromePalette, swatches: showsDark
          ? BrandLabCatalog.monochromePalette.dark : BrandLabCatalog.monochromePalette.light)

        Text(BrandLabCatalog.paletteNote)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func paletteCard(_ palette: BrandLabCatalog.Palette,
    swatches: BrandLabCatalog.Swatches) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      Text(palette.title)
        .font(MemoraTypography.rowTitle)
      Text(palette.detail)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)

      sample(swatches)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(palette.title)の表示例。記録、決定事項、操作ボタンの見本です。操作はできません。")

      LazyVGrid(columns: [GridItem(.adaptive(minimum: 82), spacing: MemoraSpacing.sm)],
        alignment: .leading, spacing: MemoraSpacing.sm) {
        ForEach(swatchList(swatches)) { swatch in
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
              .fill(BrandLabColor(hex: swatch.hex).color)
              .frame(height: 28)
              .overlay {
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                  .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
              }
            Text(swatch.name)
              .font(MemoraTypography.metadata)
              .foregroundStyle(.secondary)
            Text("#\(swatch.hex)")
              .font(MemoraTypography.metadata.monospaced())
              .foregroundStyle(.tertiary)
          }
        }
      }
      .accessibilityElement(children: .combine)
    }
    .padding(MemoraSpacing.lg)
    .memoraCard(fill: MemoraPalette.card)
  }

  private func sample(_ swatches: BrandLabCatalog.Swatches) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      HStack {
        Text("記録")
          .font(MemoraTypography.metadata.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
        Spacer()
        Text("比較表示")
          .font(MemoraTypography.metadata)
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
      }

      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text("プロジェクト会議")
          .font(MemoraTypography.rowTitle)
          .foregroundStyle(BrandLabColor(hex: swatches.ink).color)
        Text("決まったことと、次に動く人。")
          .font(.subheadline)
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
        Text("要約あり")
          .font(MemoraTypography.metadata.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.success).color)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(MemoraSpacing.md)
      .background(BrandLabColor(hex: swatches.surface).color,
        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
      .overlay {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
          .strokeBorder(BrandLabColor(hex: swatches.border).color, lineWidth: 0.5)
      }

      HStack(spacing: MemoraSpacing.sm) {
        Text("操作")
          .font(MemoraTypography.metadata.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.onAction).color)
          .padding(.horizontal, MemoraSpacing.md)
          .frame(minHeight: 36)
          .background(BrandLabColor(hex: swatches.action).color, in: Capsule())
        Text("状態色")
          .font(MemoraTypography.metadata)
          .foregroundStyle(BrandLabColor(hex: swatches.danger).color)
      }
    }
    .padding(MemoraSpacing.md)
    .background(BrandLabColor(hex: swatches.background).color,
      in: RoundedRectangle(cornerRadius: 14, style: .continuous))
  }

  private func swatchList(_ swatches: BrandLabCatalog.Swatches) -> [BrandLabCatalog.Swatch] {
    [
      .init(name: "Background", hex: swatches.background),
      .init(name: "Surface", hex: swatches.surface),
      .init(name: "Elevated", hex: swatches.elevated),
      .init(name: "Text", hex: swatches.ink),
      .init(name: "Secondary", hex: swatches.secondary),
      .init(name: "Border", hex: swatches.border),
      .init(name: "Action", hex: swatches.action),
      .init(name: "Danger", hex: swatches.danger),
      .init(name: "Warning", hex: swatches.warning),
      .init(name: "Success", hex: swatches.success),
    ]
  }
}
#endif
