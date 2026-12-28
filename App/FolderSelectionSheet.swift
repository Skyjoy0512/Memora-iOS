import SwiftUI

/// Picks one destination folder for a bulk action. It returns the choice and
/// leaves the work to the caller, so a selection of meetings, pages and sources
/// can be handled in one place.
struct FolderSelectionSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var title: String
  var message: LocalizedStringKey?
  var includesUnfiled = true
  var onSelect: (UUID?) -> Void

  var body: some View {
    NavigationStack {
      MemoraList {
        Section {
          if includesUnfiled {
            row(title: "未分類", icon: .tray, folderID: nil)
          }
          ForEach(folders, id: \.id) { folder in
            row(
              title: folder.name,
              icon: folder.icon,
              folderID: folder.id,
              depth: model.folderDepth(folder.id) - 1
            )
          }
        } footer: {
          if let message { MemoraFormFooter { Text(message) } }
        }
      }
      .navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }

  private var folders: [MemoraSpace] {
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for folder in model.childFolders(of: parent) {
        result.append(folder)
        appendChildren(of: folder.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private func row(title: String, icon: MemoraIcon, folderID: UUID?, depth: Int = 0) -> some View {
    Button {
      onSelect(folderID)
      dismiss()
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon)
          .frame(width: 24)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(title)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: 0)
      }
      .padding(.leading, CGFloat(depth) * MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }
}
