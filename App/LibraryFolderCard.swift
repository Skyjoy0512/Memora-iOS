import SwiftUI

/// One folder in the Library's two-column grid. The name leads; counts and the
/// latest content date stay secondary, and a pin appears only when pinned.
struct LibraryFolderCard: View {
  var folder: MemoraSpace
  var summary: FolderSummary
  var isSelecting = false
  var isSelected = false
  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      HStack(alignment: .top, spacing: MemoraSpacing.xs) {
        MemoraFavoriteMoment(isFavorite: folder.isFavorite == true) {
          FolderIconTile(symbol: folder.symbol, tileSize: 44, iconSize: 28)
          .accessibilityHidden(true)
        }

        Spacer(minLength: 0)

        if isSelecting, isSelected {
          Image(icon: .checkmarkCircleFill, size: MemoraIconMetrics.glyph)
            .foregroundStyle(MemoraPalette.textPrimary)
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .accessibilityHidden(true)
        } else if !isSelecting {
          // Space for the menu control overlaid at the card's top trailing edge.
          Color.clear
            .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
            .accessibilityHidden(true)
        }
      }

      Text(folder.name)
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(summary.cardCountSummary)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)

        if hasStatusLine {
          HStack(spacing: MemoraSpacing.xxs) {
            if folder.pinnedAt != nil {
              Image(icon: .pin, size: MemoraIconMetrics.accessory)
                .foregroundStyle(MemoraPalette.textSecondary)
                .accessibilityHidden(true)
            }
            if let updateLabel {
              Text(updateLabel)
                .font(MemoraTypography.metadata)
                .foregroundStyle(MemoraPalette.textSecondary)
                .lineLimit(1)
            }
          }
          .fixedSize(horizontal: false, vertical: true)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(MemoraSpacing.md)
    .frame(maxWidth: .infinity,
           minHeight: typeSize.isAccessibilitySize ? 0 : 172,
           alignment: .topLeading)
    .background(
      MemoraPalette.card,
      in: RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
    )
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .strokeBorder(MemoraPalette.border.opacity(0.65), lineWidth: 0.5)
    }
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      if isSelecting && isSelected {
        RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
          .strokeBorder(MemoraPalette.focus, lineWidth: 1.5)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(accessibilityLabel)
    .accessibilityValue(isSelecting ? (isSelected ? "選択済み" : "未選択") : "")
    .accessibilityHint(isSelecting ? "タップして選択を切り替えます" : "フォルダを開きます")
    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
  }

  private var updateLabel: String? {
    summary.latestActivity.map { "\(MemoraFormat.shortDate($0))更新" }
  }

  private var hasStatusLine: Bool {
    folder.pinnedAt != nil || updateLabel != nil
  }

  private var accessibilityLabel: String {
    var parts = [folder.name, summary.countSummary]
    if let updateLabel { parts.append(updateLabel) }
    if folder.pinnedAt != nil { parts.append("ピン留め") }
    return parts.joined(separator: "、")
  }
}
