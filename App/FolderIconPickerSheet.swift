import SwiftUI

/// Changes an existing folder's symbol from its workspace menu. Selecting a
/// symbol saves it immediately; cancelling leaves the stored value untouched.
struct FolderIconPickerSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var space: MemoraSpace
  @State private var failure = false

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          FolderIconPicker(selection: Binding(
            get: { FolderIcon.resolve(space.symbol) },
            set: { icon in
              guard icon.rawValue != space.symbol else {
                dismiss()
                return
              }
              if model.setFolderSymbol(space.id, symbol: icon.rawValue) {
                dismiss()
              } else {
                failure = true
              }
            }
          ))
        } header: {
          Text("図柄")
        } footer: {
          Text("図柄はライブラリのカードと行、フォルダの先頭に表示されます。")
        }
      }
      .navigationTitle("フォルダの図柄")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
        }
      }
      .alert("図柄を変更できませんでした", isPresented: $failure) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("保存先の状態を確認して、もう一度お試しください。")
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
  }
}
