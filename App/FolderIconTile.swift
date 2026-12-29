import SwiftUI

/// One folder symbol on its tile. With a tone it sits on the folder's colour;
/// without one it stays on the neutral `MemoraPalette.selection` tile, for
/// choosing a symbol before a colour matters.
struct FolderIconTile: View {
  var symbol: String
  var tileSize: CGFloat = 44
  var iconSize: CGFloat = 28
  var tone: MemoraTone? = nil

  private var icon: FolderIcon { FolderIcon.resolve(symbol) }

  var body: some View {
    Group {
      if let tone {
        glyph
          .memoraTone(tone, radius: tileSize * 0.28)
      } else {
        glyph
          .foregroundStyle(MemoraPalette.textPrimary)
          .background(
            MemoraPalette.selection,
            in: RoundedRectangle(cornerRadius: tileSize * 0.28, style: .continuous)
          )
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(icon.accessibilityName)
  }

  private var glyph: some View {
    MemoraFolderGlyph(symbol: icon.rawValue, size: iconSize)
      .frame(width: tileSize, height: tileSize)
  }
}
