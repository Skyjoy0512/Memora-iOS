import SwiftUI

/// Selects one of the monochrome folder symbols. The same grid is used when
/// creating a folder and when changing a folder's symbol from its workspace.
struct FolderIconPicker: View {
  @Binding var selection: FolderIcon

  private let columns = [GridItem(.adaptive(minimum: 48), spacing: MemoraSpacing.sm)]

  var body: some View {
    LazyVGrid(columns: columns, spacing: MemoraSpacing.md) {
      ForEach(FolderIcon.allCases) { icon in
        let isSelected = selection == icon
        Button {
          selection = icon
        } label: {
          FolderIconTile(symbol: icon.rawValue, tileSize: 48, iconSize: 28)
            .overlay {
              if isSelected {
                RoundedRectangle(cornerRadius: 48 * 0.28, style: .continuous)
                  .strokeBorder(MemoraPalette.focus, lineWidth: 2)
              }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.accessibilityName)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("folder.icon.\(icon.rawValue)")
      }
    }
    .padding(.vertical, MemoraSpacing.xs)
  }
}
