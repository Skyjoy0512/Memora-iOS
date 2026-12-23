import SwiftUI

/// One folder symbol on its neutral tile: a template glyph tinted with
/// `textPrimary` over `MemoraPalette.selection`, never a per-folder colour.
struct FolderIconTile: View {
  var symbol: String
  var tileSize: CGFloat = 44
  var iconSize: CGFloat = 28

  private var icon: FolderIcon { FolderIcon.resolve(symbol) }

  var body: some View {
    Image(icon.assetName)
      .renderingMode(.template)
      .resizable()
      .scaledToFit()
      .foregroundStyle(MemoraPalette.textPrimary)
      .frame(width: iconSize, height: iconSize)
      .frame(width: tileSize, height: tileSize)
      .background(
        MemoraPalette.selection,
        in: RoundedRectangle(cornerRadius: tileSize * 0.28, style: .continuous)
      )
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(icon.accessibilityName)
  }
}
