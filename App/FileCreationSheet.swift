import SwiftUI

struct FileCreationSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var folderName = ""
  @State private var symbol: FolderIcon = .folder
  @FocusState private var isNameFocused: Bool

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          TextField("例：開発定例会", text: $folderName)
            .focused($isNameFocused)
            .textInputAutocapitalization(.sentences)
            .submitLabel(.done)
            .onSubmit(createFolder)
        } header: { MemoraFormHeader { Text("フォルダ名") } }

        Section {
          FolderIconPicker(selection: $symbol)
        } header: {
          MemoraFormHeader {
            Text("図柄")
          }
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
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("作成", action: createFolder)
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
    guard let id = model.addFolder(name: trimmed, parentID: nil, symbol: symbol.rawValue) else { return }
    model.openProject(id)
    dismiss()
  }
}
