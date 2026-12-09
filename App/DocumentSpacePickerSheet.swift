import SwiftUI

/// Files a page under a local workspace, or under none.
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
              .foregroundStyle(.red)
          }
        }
        Section {
          Button("新しいプロジェクトを作成", icon: .folderBadgePlus) {
            newProjectName = ""
            isCreatingProject = true
          }
          row(title: "未分類", symbol: .tray, isSelected: currentSpaceID == nil) {
            move(to: nil)
          }
          ForEach(model.spaces) { space in
            row(title: space.name, symbol: space.icon, isSelected: currentSpaceID == space.id) {
              move(to: space.id)
            }
          }
        } footer: {
          Text("ページの所属プロジェクトを変更します。プロジェクト内で作ったページは、未分類に戻すとライブラリに戻ります。")
        }
      }
      .navigationTitle("プロジェクト")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
    }
    .confirmationDialog("所属するプロジェクトを変更しますか？", isPresented: $isChangeConfirmationPresented, titleVisibility: .visible) {
      Button("変更", role: .destructive) {
        if let destination = pendingDestination { performMove(to: destination) }
        pendingDestination = nil
      }
      Button("キャンセル", role: .cancel) { pendingDestination = nil }
    } message: {
      Text("このページは、いまのプロジェクトから外れて新しいプロジェクトに移ります。本文と変更履歴は削除されません。")
    }
    .alert("新しいプロジェクト", isPresented: $isCreatingProject) {
      TextField("プロジェクト名", text: $newProjectName)
      Button("作成") { createProjectAndMove() }
      Button("キャンセル", role: .cancel) {}
    } message: {
      Text("このページを追加するプロジェクトを、名前だけで作成します。")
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
    guard !name.isEmpty, let projectID = model.addSpace(name: name),
          model.moveDocument(documentID, to: projectID) else {
      moveFailed = true
      return
    }
    model.noteProjectUsed(projectID)
    dismiss()
  }

  private func row(title: String, symbol: MemoraIcon, isSelected: Bool,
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
      .frame(minHeight: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
      .accessibilityElement(children: .combine)
      .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    .buttonStyle(.plain)
  }
}
