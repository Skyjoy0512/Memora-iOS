import SwiftUI

struct FileCreationSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var folderName = ""
  @FocusState private var isNameFocused: Bool

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section("フォルダ名") {
          TextField("例：開発定例会", text: $folderName)
            .focused($isNameFocused)
            .textInputAutocapitalization(.sentences)
            .submitLabel(.done)
            .onSubmit(createFolder)
        }

        Section {
          Label("作成後に録音したり、ライブラリのファイルを追加したりできます。", icon: .folder)
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
      }
      .navigationTitle("フォルダを作成")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          ToolbarIconButton("作成", icon: .plus, action: createFolder)
            .disabled(folderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
    .presentationDetents([.medium, .large])
    .task { isNameFocused = true }
    .presentationDragIndicator(.visible)
  }

  private func createFolder() {
    let trimmed = folderName.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    guard let id = model.addFolder(name: trimmed, parentID: nil) else { return }
    model.openProject(id)
    dismiss()
  }
}
