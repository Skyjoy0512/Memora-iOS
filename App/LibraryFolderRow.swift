import SwiftUI

/// A folder at the Library's root, as a flat row: its cover is a small stamp
/// of the brand artwork, and the name and contents sit on the canvas.
struct LibraryFolderRow: View {
  var folder: MemoraSpace
  var count: Int
  var childCount: Int

  @Environment(\.dynamicTypeSize) private var typeSize

  var body: some View {
    HStack(spacing: MemoraSpacing.md) {
      MemoraProjectCover(
        projectID: folder.id,
        width: typeSize.isAccessibilitySize ? 64 : 52,
        height: typeSize.isAccessibilitySize ? 36 : 30
      )
      VStack(alignment: .leading, spacing: 3) {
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
      .frame(maxWidth: .infinity, alignment: .leading)
      if folder.isFavorite == true {
        Image(icon: .starFill, size: 11)
          .foregroundStyle(MemoraPalette.textSecondary)
          .accessibilityHidden(true)
      }
      Image(icon: .chevronRight, size: 11)
        .foregroundStyle(MemoraPalette.textSecondary.opacity(0.7))
        .accessibilityHidden(true)
    }
    .padding(.vertical, 12)
    .contentShape(Rectangle())
    .accessibilityElement(children: .combine)
  }

  private var detail: String {
    var parts: [String] = []
    if count > 0 { parts.append("\(count)件") }
    if childCount > 0 { parts.append("フォルダ\(childCount)件") }
    return parts.isEmpty ? "空のフォルダ" : parts.joined(separator: " · ")
  }
}
