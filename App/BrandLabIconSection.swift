#if DEBUG
import SwiftUI

/// Compares the monochrome app icon's field, ink and symbol occupancy.
/// Rounded corners are a preview only; iOS applies the mask.
struct BrandLabIconSection: View {
  var body: some View {
    BrandLabSection(number: "02", title: "アプリアイコン", status: "初期評価", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        HStack(spacing: MemoraSpacing.lg) {
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .light,
            accessibilityLabel: "モノクロアイコン、ライト")
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .dark,
            accessibilityLabel: "モノクロアイコン、ダーク")
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("本番の初期評価")
              .font(.subheadline.weight(.semibold))
            Text("黒背景・白シンボル 76%")
              .font(MemoraTypography.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }

        Divider()

        HStack(spacing: MemoraSpacing.lg) {
          iconPreview(assetName: "MemoraMonoIcon76Light", scheme: .light,
            accessibilityLabel: "白背景・黒シンボル、比較")
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("白背景・黒シンボル（比較）")
              .font(.subheadline.weight(.semibold))
            Text("同じ 76% の幾何学。初期評価では採用しません。")
              .font(MemoraTypography.caption)
              .foregroundStyle(.secondary)
          }
          Spacer(minLength: 0)
        }

        Divider()

        ForEach(BrandLabCatalog.iconCandidates) { candidate in
          candidateRow(candidate)
          if candidate.id != BrandLabCatalog.iconCandidates.last?.id {
            Divider()
          }
        }

        Text(BrandLabCatalog.iconNote)
          .font(MemoraTypography.metadata)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func candidateRow(_ candidate: BrandLabCatalog.IconCandidate) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(spacing: MemoraSpacing.sm) {
        Text("シンボル幅 \(candidate.occupancy)%")
          .font(.subheadline.weight(.semibold))
        if candidate.isPreferredComparison {
          BrandLabStatusPill(text: "初期評価", emphasis: .neutral)
        }
        Spacer(minLength: 0)
      }
      HStack(spacing: MemoraSpacing.xl) {
        iconPreview(assetName: candidate.assetName, scheme: .light,
          accessibilityLabel: "\(candidate.occupancy)パーセント、ライト")
        iconPreview(assetName: candidate.assetName, scheme: .dark,
          accessibilityLabel: "\(candidate.occupancy)パーセント、ダーク")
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
        .font(.caption2)
        .foregroundStyle(.secondary)
    }
  }
}
#endif
