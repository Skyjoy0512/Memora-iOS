import SwiftUI

extension EnvironmentValues {
  @Entry var folderIconNamespace: Namespace.ID?
}

/// Selects one of the monochrome folder symbols. The same grid is used when
/// creating a folder and when changing a folder's symbol from its workspace.
struct FolderIconPicker: View {
  @Binding var selection: FolderIcon
  @Environment(\.folderIconNamespace) private var namespace
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private let columns = Array(repeating: GridItem(.flexible(), spacing: MemoraSpacing.xs), count: 6)

  var body: some View {
    LazyVGrid(columns: columns, spacing: MemoraSpacing.sm) {
      ForEach(FolderIcon.allCases) { icon in
        let isSelected = selection == icon
        Button {
          guard !isSelected else { return }
          InteractionFeedback.shared.send(.selection)
          withAnimation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.72)) {
            selection = icon
          }
        } label: {
          let tile = FolderIconTile(symbol: icon.rawValue, tileSize: 48, iconSize: 27)
            .overlay {
              if isSelected {
                RoundedRectangle(cornerRadius: 48 * 0.28, style: .continuous)
                  .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
              }
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
          Group {
            if let namespace {
              tile.matchedGeometryEffect(id: isSelected ? "folderIcon.preview" : icon.rawValue,
                                         in: namespace)
            } else {
              tile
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
