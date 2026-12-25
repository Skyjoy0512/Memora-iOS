#if DEBUG
import SwiftUI

/// Shows the current app icon in both appearances. The old occupancy studies
/// and their comparison rasters are gone; the current icon is the only record.
struct BrandLabIconSection: View {
  var body: some View {
    BrandLabSection(number: "02", title: "アプリアイコン", status: "本番採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        HStack(spacing: MemoraSpacing.lg) {
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .light,
            accessibilityLabel: "手描きアイコン、ライト")
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .dark,
            accessibilityLabel: "手描きアイコン、ダーク")
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("現在のアイコン")
              .font(.subheadline.weight(.semibold))
            Text("白背景・黒／黒背景・白\n手描きマーク 68%")
              .font(MemoraTypography.metadata)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }
      }
    }
  }

  private func iconPreview(assetName: String, scheme: ColorScheme,
    accessibilityLabel: String) -> some View {
    VStack(spacing: MemoraSpacing.xs) {
      Image(assetName)
        .resizable()
        .scaledToFit()
        .frame(width: 72, height: 72)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
        }
        .environment(\.colorScheme, scheme)
        .accessibilityLabel(accessibilityLabel)
      Text(scheme == .dark ? "ダーク" : "ライト")
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
    }
  }
}
#endif
