#if DEBUG
import SwiftUI

/// The eight fixed monochrome compositions used by compact project covers.
struct BrandLabArtworkSection: View {
  private struct Artwork: Identifiable {
    var id: Int { number }
    var number: Int
    var title: String
    var assetName: String
  }

  private let artworks = (1...8).map {
    Artwork(number: $0, title: String(format: "%02d", $0),
      assetName: String(format: "MemoraMonoCover%02d", $0))
  }

  var body: some View {
    BrandLabSection(number: "06", title: "アートワーク", status: "本番採用", emphasis: .neutral) {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("""
        正円・水平矩形・異なる長さ・ネガティブスペースだけで構成した8つのモノトーン構図です。\
        ブランド検討用のアートワークで、正式ロゴの代替ではありません。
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
        .accessibilityLabel("モノトーンアートワーク \(artwork.number)")
      Text(artwork.title)
        .font(.caption.monospacedDigit().weight(.medium))
      Text("Monochrome · artwork")
        .font(.caption2)
        .foregroundStyle(.tertiary)
    }
  }
}
#endif
