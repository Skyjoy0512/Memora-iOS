import SwiftUI

/// Moves one folder under another. The destination list leaves out the folder
/// itself and everything below it, so a cycle cannot be picked, and the remaining
/// depth is checked before saving.
struct MoveFolderSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var folder: MemoraSpace
  @State private var failure: String?

  var body: some View {
    NavigationStack {
      MemoraList {
        if let failure {
          Section {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        Section {
          destinationRow(title: "トップレベル", parentID: nil, icon: .tray)
          ForEach(destinations, id: \.id) { destination in
            destinationRow(
              title: destination.name,
              parentID: destination.id,
              icon: destination.icon,
              depth: model.folderDepth(destination.id) - 1
            )
          }
        } footer: {
          Text("フォルダを移動しても、中の議事録・資料・チャット・成果物は変わりません。")
        }
      }
      .navigationTitle("「\(folder.name)」を移動")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }

  private var destinations: [MemoraSpace] {
    let excluded = model.descendantFolderIDs(of: folder.id)
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for child in model.childFolders(of: parent) where !excluded.contains(child.id) {
        result.append(child)
        appendChildren(of: child.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private func destinationRow(
    title: String,
    parentID: UUID?,
    icon: MemoraIcon,
    depth: Int = 0
  ) -> some View {
    Button {
      move(to: parentID)
    } label: {
      HStack(spacing: MemoraSpacing.md) {
        Image(icon: icon)
          .frame(width: 24)
          .foregroundStyle(MemoraPalette.textSecondary)
        Text(title)
          .foregroundStyle(MemoraPalette.textPrimary)
        Spacer(minLength: 0)
        if parentID == folder.parentFolderID, title != "トップレベル" {
          Text("現在")
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.leading, CGFloat(depth) * MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private func move(to parentID: UUID?) {
    if model.moveFolder(folder.id, to: parentID) {
      InteractionFeedback.shared.send(.success)
      dismiss()
    } else {
      failure = "この場所には移動できません。フォルダの階層と循環を確認してください。"
      InteractionFeedback.shared.send(.error)
    }
  }
}
