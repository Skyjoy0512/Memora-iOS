#if DEBUG
import SwiftUI

/// The eight fixed compositions from A01. The compact cover is used in project
/// rows; the full compositions remain review/poster candidates.
struct BrandLabArtworkSection: View {
  private struct Artwork: Identifiable {
    var id: Int { number }
    var number: Int
    var title: String
    var assetName: String
  }

  private let artworks = [
    Artwork(number: 1, title: "Still Life", assetName: "MemoraArtwork01"),
    Artwork(number: 2, title: "Archive", assetName: "MemoraArtwork02"),
    Artwork(number: 3, title: "Fragment", assetName: "MemoraArtwork03"),
    Artwork(number: 4, title: "Dialogue", assetName: "MemoraArtwork04"),
    Artwork(number: 5, title: "Strata", assetName: "MemoraArtwork05"),
    Artwork(number: 6, title: "Orbit", assetName: "MemoraArtwork06"),
    Artwork(number: 7, title: "Monograph", assetName: "MemoraArtwork07"),
    Artwork(number: 8, title: "Balance", assetName: "MemoraArtwork08"),
  ]

  var body: some View {
    BrandLabSection(number: "06", title: "アートワーク", status: "一部採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        A01の固定8構図です。用途・サイズで選ぶ比較用で、正式ロゴの代替ではありません。\\
        Compact coverはプロジェクト一覧に採用し、8構図は比較記録として残しています。
        """)
        .font(MemoraTypography.metadata)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

        LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: MemoraSpacing.md)],
          alignment: .leading, spacing: MemoraSpacing.md) {
          ForEach(artworks) { artwork in
            artworkTile(artwork)
          }
        }

        Text("Compact cover（プロジェクト一覧に採用）")
          .font(.headline)
        compactCoverSample
        Text("プロジェクトIDの安定ハッシュから8構図を選び、一覧行のタイトル左に44×25で表示します。カードの高さは変えません。長いタイトルと文字拡大は未検証です。")
          .font(MemoraTypography.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
      }
    }
  }

  private func artworkTile(_ artwork: Artwork) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
      Image(artwork.assetName)
        .resizable()
        .aspectRatio(16 / 9, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
          RoundedRectangle(cornerRadius: 8, style: .continuous)
            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
        }
        .accessibilityLabel("アートワーク \(artwork.number)、\(artwork.title)")
      Text("\(String(format: "%02d", artwork.number)) \(artwork.title)")
        .font(.caption.weight(.medium))
      Text("A01 · 比較記録")
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }
  }

  private var compactCoverSample: some View {
    HStack(spacing: MemoraSpacing.md) {
      Image("MemoraArtwork01")
        .resizable()
        .aspectRatio(16 / 9, contentMode: .fill)
        .frame(width: 64, height: 36)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
      VStack(alignment: .leading, spacing: MemoraSpacing.xxs) {
        Text("プロジェクト会議")
          .font(.body.weight(.medium))
        Text("記録 8件 · 1時間前")
          .font(MemoraTypography.caption)
          .foregroundStyle(.secondary)
      }
      Spacer(minLength: 0)
    }
    .padding(MemoraSpacing.md)
    .memoraCard(fill: MemoraPalette.elevated)
    .accessibilityElement(children: .combine)
    .accessibilityLabel("Compact coverの表示例。プロジェクト会議、記録8件、1時間前。")
  }
}
#endif
