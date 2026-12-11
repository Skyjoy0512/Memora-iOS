import SwiftUI

/// A folder at the Library's root. Its cover is the card's banner, so each
/// space carries the brand artwork rather than another flat tile.
struct LibraryFolderCard: View {
  var folder: MemoraSpace
  var count: Int
  var childCount: Int

  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.colorScheme) private var colorScheme

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Image(MemoraProjectCover.assetName(for: folder.id))
        .resizable()
        .aspectRatio(contentMode: .fill)
        .frame(maxWidth: .infinity)
        .frame(height: typeSize.isAccessibilitySize ? 60 : 72)
        .clipped()
        .overlay(alignment: .bottomTrailing) {
          if folder.isFavorite == true {
            Image(icon: .starFill, size: 10)
              .foregroundStyle(MemoraPalette.textPrimary)
              .padding(6)
              .background(MemoraPalette.background.opacity(0.86), in: Circle())
              .padding(8)
              .accessibilityHidden(true)
          }
        }

      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(folder.name)
          .font(.headline)
          .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
          .fixedSize(horizontal: false, vertical: true)
        Text(detail)
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineLimit(2)
          .fixedSize(horizontal: false, vertical: true)
      }
      .padding(MemoraSpacing.md)
      .frame(maxWidth: .infinity, alignment: .leading)
    }
    .background(MemoraPalette.card)
    .clipShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .overlay {
      RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
        .strokeBorder(MemoraPalette.border.opacity(colorScheme == .dark ? 0.8 : 0.5),
                      lineWidth: 0.5)
    }
    .shadow(color: .black.opacity(colorScheme == .dark ? 0 : 0.035),
            radius: 8, y: 3)
    .contentShape(RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous))
    .accessibilityElement(children: .combine)
  }

  private var detail: String {
    var parts: [String] = []
    if count > 0 { parts.append("\(count)件") }
    if childCount > 0 { parts.append("フォルダ\(childCount)件") }
    return parts.isEmpty ? "空のフォルダ" : parts.joined(separator: " · ")
  }
}
