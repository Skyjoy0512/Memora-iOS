import SwiftUI

/// Creates a folder at the root of the Library or inside the folder that is
/// open. Five levels are the practical limit; the sheet says so before the
/// person types rather than refusing after.
struct FolderCreationSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var parentID: UUID?
  var onCreated: (UUID) -> Void = { _ in }
  /// Shown when the folder is created; the caller can open it instead.
  @State private var name = ""
  @State private var symbol: FolderIcon = .folder
  @State private var failure: String?
  @FocusState private var isNameFocused: Bool

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          TextField("例：開発定例会", text: $name)
            .focused($isNameFocused)
            .textInputAutocapitalization(.sentences)
            .submitLabel(.done)
            .onSubmit(create)
        } header: {
          Text("フォルダ名")
        } footer: {
          if let parent {
            Text("「\(parent.name)」の中に作成します。\(remainingDepthMessage)")
          } else {
            Text("ライブラリの一番上に作成します。\(remainingDepthMessage)")
          }
        }

        Section {
          FolderIconPicker(selection: $symbol)
        } header: {
          Text("図柄")
        } footer: {
          Text("最初は標準の図柄です。あとから「その他」で変更できます。")
        }

        if let failure {
          Section {
            Label(failure, icon: .exclamationmarkTriangle)
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.danger)
          }
        }

        Section {
          Label("フォルダには議事録・PDF・Web・ノート・成果物をまとめられます。",
                icon: .folder)
            .font(MemoraTypography.secondary)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
      }
      .navigationTitle("新しいフォルダ")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) { dismiss() }
        }
        ToolbarItem(placement: .confirmationAction) {
          ToolbarIconButton("作成", icon: .plus, action: create)
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
    }
    .presentationDetents([.medium, .large])
    .presentationDragIndicator(.visible)
    .task { isNameFocused = true }
  }

  private var parent: MemoraSpace? {
    parentID.flatMap { model.space(id: $0) }
  }

  private var remainingDepthMessage: String {
    let used = parentID.map { model.folderDepth($0) } ?? 0
    let remaining = MemoraModel.maximumFolderDepth - used - 1
    return remaining <= 0
      ? "これ以上深いフォルダは作成できません。"
      : "あと\(remaining)階層まで作成できます。"
  }

  private func create() {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return }
    guard let id = model.addFolder(name: trimmed, parentID: parentID, symbol: symbol.rawValue) else {
      failure = "フォルダを作成できませんでした。保存先と階層を確認してください。"
      InteractionFeedback.shared.send(.error)
      return
    }
    InteractionFeedback.shared.send(.success)
    onCreated(id)
    dismiss()
  }
}
