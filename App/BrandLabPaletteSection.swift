#if DEBUG
import SwiftUI

/// Compares the previous v1 canvas with the adopted Paper palette. The sample
/// is self-contained; production reads `MemoraPalette` directly.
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

        paletteCard(BrandLabCatalog.currentPalette, swatches: showsDark
          ? BrandLabCatalog.currentPalette.dark : BrandLabCatalog.currentPalette.light)
        paletteCard(BrandLabCatalog.warmPalette, swatches: showsDark
          ? BrandLabCatalog.warmPalette.dark : BrandLabCatalog.warmPalette.light)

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
      HStack(alignment: .firstTextBaseline, spacing: MemoraSpacing.sm) {
        Text(palette.title)
          .font(.headline)
        if palette.isCandidate {
          BrandLabStatusPill(text: "未承認", emphasis: .candidate)
        }
        Spacer(minLength: 0)
      }
      Text(palette.detail)
        .font(MemoraTypography.caption)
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
              .font(.caption2)
              .foregroundStyle(.secondary)
            Text("#\(swatch.hex)")
              .font(.caption2.monospaced())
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
          .font(.caption.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
        Spacer()
        Text("比較表示")
          .font(.caption2)
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
      }

      VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
        Text("プロジェクト会議")
          .font(.headline)
          .foregroundStyle(BrandLabColor(hex: swatches.ink).color)
        Text("決まったことと、次に動く人。")
          .font(.subheadline)
          .foregroundStyle(BrandLabColor(hex: swatches.secondary).color)
        Text("要約あり")
          .font(.caption.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.success).color)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(MemoraSpacing.md)
      .background(BrandLabColor(hex: swatches.surface).color,
        in: RoundedRectangle(cornerRadius: 12, style: .continuous))

      HStack(spacing: MemoraSpacing.sm) {
        Text("開く")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.onAction).color)
          .frame(maxWidth: .infinity)
          .padding(.vertical, 11)
          .background(BrandLabColor(hex: swatches.action).color,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous))

        Text("共有")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(BrandLabColor(hex: swatches.ink).color)
          .padding(.horizontal, MemoraSpacing.lg)
          .padding(.vertical, 10)
          .background(BrandLabColor(hex: swatches.background).color,
            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
          .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
              .strokeBorder(BrandLabColor(hex: swatches.controlBorder).color, lineWidth: 1)
          }
      }
    }
    .padding(MemoraSpacing.lg)
    .background(BrandLabColor(hex: swatches.background).color,
      in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: 16, style: .continuous)
        .strokeBorder(BrandLabColor(hex: swatches.border).color, lineWidth: 1)
    }
  }

  private struct Swatch: Identifiable {
    var id: String { name }
    var name: String
    var hex: String
  }

  private func swatchList(_ swatches: BrandLabCatalog.Swatches) -> [Swatch] {
    [
      Swatch(name: "背景", hex: swatches.background),
      Swatch(name: "面", hex: swatches.surface),
      Swatch(name: "文字", hex: swatches.ink),
      Swatch(name: "補助文字", hex: swatches.secondary),
      Swatch(name: "罫線", hex: swatches.border),
      Swatch(name: "操作", hex: swatches.action),
      Swatch(name: "成功", hex: swatches.success),
      Swatch(name: "警告", hex: swatches.warning),
      Swatch(name: "エラー", hex: swatches.danger),
    ]
  }
}
#endif
