import SwiftUI

/// The 40pt folder mark used in pickers: the folder's own monochrome symbol, or
/// a Lucide glyph on the same neutral tile for system destinations.
struct MinutesFolderTile: View {
  var symbol: String?
  var icon: MemoraIcon = .tray

  var body: some View {
    if let symbol {
      FolderIconTile(symbol: symbol, tileSize: MinutesLayout.folderTile, iconSize: MinutesLayout.folderIcon)
    } else {
      Image(icon: icon, size: MinutesLayout.folderIcon)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MinutesLayout.folderTile, height: MinutesLayout.folderTile)
        .background(
          MemoraPalette.selection,
          in: RoundedRectangle(cornerRadius: MinutesLayout.folderTile * 0.28, style: .continuous)
        )
        .accessibilityHidden(true)
    }
  }
}
