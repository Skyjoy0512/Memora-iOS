#if DEBUG
import SwiftUI

/// Places the approved icon beside the supplied 60/66/72 occupancy studies.
/// The rounded corners are only a preview; iOS applies the real mask.
struct BrandLabIconSection: View {
  var body: some View {
    BrandLabSection(number: "02", title: "アプリアイコン", status: "比較候補") {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        HStack(spacing: MemoraSpacing.lg) {
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .light,
            accessibilityLabel: "現行アイコン、ライト")
          iconPreview(assetName: "MemoraCurrentAppIcon", scheme: .dark,
            accessibilityLabel: "現行アイコン、ダーク")
          VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
            Text("v1（現行）")
              .font(.subheadline.weight(.semibold))
            Text("シンボル70% · 承認済み")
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
        Text("実輪郭 \(candidate.occupancy)%")
          .font(.subheadline.weight(.semibold))
        if candidate.isPreferredComparison {
          BrandLabStatusPill(text: "推奨比較", emphasis: .candidate)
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
