import SwiftUI

/// Files a page under a folder, or under none.
struct DocumentSpacePickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var documentID: UUID
  @State private var moveFailed = false
  @State private var isCreatingProject = false
  @State private var newProjectName = ""
  @State private var pendingDestination: UUID?
  @State private var isChangeConfirmationPresented = false

  var body: some View {
    NavigationStack {
      MemoraList {
        if let message = model.persistenceFailureMessage {
          Section {
            Label(message, icon: .exclamationmarkTriangle)
              .foregroundStyle(MemoraPalette.danger)
          }
        }
        Section {
          Button("新しいフォルダを作成", icon: .folderBadgePlus) {
            newProjectName = ""
            isCreatingProject = true
          }
          row(title: "未分類", symbol: .tray, isSelected: currentSpaceID == nil) {
            move(to: nil)
          }
          ForEach(flattenedFolders, id: \.id) { space in
            row(title: space.name, symbol: space.icon, depth: model.folderDepth(space.id) - 1,
                isSelected: currentSpaceID == space.id) {
              move(to: space.id)
            }
          }
        } footer: {
          MemoraFormFooter { Text("成果物の保存先フォルダを変更します。未分類に戻しても成果物と変更履歴は残ります。") }
        }
      }
      .navigationTitle("フォルダ")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .confirmationDialog("保存先のフォルダを変更しますか？", isPresented: $isChangeConfirmationPresented, titleVisibility: .visible) {
      Button("変更", role: .destructive) {
        if let destination = pendingDestination { performMove(to: destination) }
        pendingDestination = nil
      }
      Button("やめる", role: .cancel) { pendingDestination = nil }
    } message: {
      Text("この成果物の保存先を新しいフォルダへ移します。本文と変更履歴は削除されません。")
    }
    .alert("新しいフォルダ", isPresented: $isCreatingProject) {
      TextField("フォルダ名", text: $newProjectName)
      Button("作成") { createProjectAndMove() }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("この成果物を移動するフォルダを、名前だけで作成します。")
    }
    .presentationDetents([.medium, .large])
    .alert("移動できませんでした", isPresented: $moveFailed) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("保存先の状態を確認して、もう一度お試しください。")
    }
  }

  private var currentSpaceID: UUID? {
    model.document(id: documentID)?.spaceID
  }

  private func move(to spaceID: UUID?) {
    if let current = currentSpaceID, let spaceID, current != spaceID {
      pendingDestination = spaceID
      isChangeConfirmationPresented = true
      return
    }
    performMove(to: spaceID)
  }

  private func performMove(to spaceID: UUID?) {
    guard model.moveDocument(documentID, to: spaceID) else {
      moveFailed = true
      return
    }
    dismiss()
  }

  private func createProjectAndMove() {
    let name = newProjectName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !name.isEmpty, let projectID = model.addFolder(name: name, parentID: nil),
          model.moveDocument(documentID, to: projectID) else {
      moveFailed = true
      return
    }
    model.noteProjectUsed(projectID)
    dismiss()
  }

  private var flattenedFolders: [MemoraSpace] {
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

  private func row(title: String, symbol: MemoraIcon, depth: Int = 0, isSelected: Bool,
                   action: @escaping () -> Void) -> some View {
    Button(action: action) {
      HStack(spacing: 12) {
        Image(icon: symbol)
          .frame(width: 24)
          .foregroundStyle(.primary)
        Text(title)
          .foregroundStyle(.primary)
        Spacer(minLength: 0)
        if isSelected {
          Image(icon: .checkmark, size: 17)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .padding(.leading, CGFloat(depth) * MemoraSpacing.lg)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    .buttonStyle(.plain)
  }
}
