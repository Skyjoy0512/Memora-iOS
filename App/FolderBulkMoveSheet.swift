import SwiftUI

/// Chooses one destination for several selected folders. The list omits the
/// selection and its descendants, so a move can never create a cycle.
struct FolderBulkMoveSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var folderIDs: Set<UUID>
  var onMove: (UUID?) -> Bool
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
            destinationRow(title: destination.name, parentID: destination.id,
                           icon: destination.icon, depth: model.folderDepth(destination.id) - 1)
          }
        } footer: {
          MemoraFormFooter {
            Text("選択した\(folderIDs.count)件のフォルダを移動します。中のノート・資料・チャット・成果物は変わりません。")
          }
        }
      }
      .navigationTitle("\(folderIDs.count)件を移動")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
      }
    }
    .presentationDetents([.medium, .large])
  }

  private var destinations: [MemoraSpace] {
    var excluded = Set<UUID>()
    for id in folderIDs {
      excluded.formUnion(model.descendantFolderIDs(of: id))
    }
    let heights = folderIDs.map { model.folderSubtreeHeight($0) }.max() ?? 1
    var result: [MemoraSpace] = []
    func appendChildren(of parent: UUID?) {
      for child in model.childFolders(of: parent)
      where !excluded.contains(child.id) && child.archivedAt == nil {
        if model.folderDepth(child.id) + heights <= MemoraModel.maximumFolderDepth {
          result.append(child)
        }
        appendChildren(of: child.id)
      }
    }
    appendChildren(of: nil)
    return result
  }

  private func destinationRow(title: String, parentID: UUID?, icon: MemoraIcon, depth: Int = 0) -> some View {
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
      }
      .padding(.leading, CGFloat(depth) * MemoraSpacing.lg)
      .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
  }

  private func move(to parentID: UUID?) {
    if onMove(parentID) {
      InteractionFeedback.shared.send(.success)
      dismiss()
    } else {
      failure = "この場所には移動できません。入れ子の選択と階層の深さを確認してください。"
      InteractionFeedback.shared.send(.error)
    }
  }
}
