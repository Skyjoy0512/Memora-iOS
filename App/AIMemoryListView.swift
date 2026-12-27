import SwiftUI

/// Every memory entry, with search, editing, adding and deleting.
struct AIMemoryListView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var isAdding = false
  @State private var newText = ""
  @State private var editing: AIMemory?
  @State private var query = ""
  @State private var isConfirmingDeleteAll = false
  @State private var operationWorkspaceID: String?
  @State private var failed = false

  var body: some View {
    let memories = model.visibleAIMemories.filter { query.isEmpty || $0.text.localizedStandardContains(query) }

    MemoraForm {
      Section {
        if memories.isEmpty {
          if query.isEmpty {
            MemoraEmptyState(illustration: .notebook, title: "まだ何も覚えていません")
              .listRowBackground(Color.clear)
              .listRowSeparator(.hidden)
          } else {
            MemoraEmptyNote("一致する記憶はありません")
          }
        } else {
          ForEach(memories) { memory in
            memoryRow(memory)
          }
        }

        Button("覚えることを追加", icon: .plus, size: 22) {
          newText = ""
          operationWorkspaceID = model.currentTeamID
          isAdding = true
        }
        .font(MemoraTypography.body)
        .frame(minHeight: MemoraSpacing.touchTarget)
      } footer: {
        Text("このiPhoneに保存されます。「現在有効」で確認済みの通常の記憶だけを、質問に応じて選んだAIへ送ります。過去・未確認・矛盾・機微情報は自動利用しません。")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }

      if !memories.isEmpty {
        Section {
          Button("すべて削除", role: .destructive) {
            operationWorkspaceID = model.currentTeamID
            isConfirmingDeleteAll = true
          }
          .font(MemoraTypography.body)
          .frame(minHeight: MemoraSpacing.touchTarget)
        }
      }
    }
    .navigationTitle("覚えていること")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
        ToolbarIconButton("閉じる", icon: .xmark) { dismiss() }
      }
      ToolbarActionItem(usesSystemBackground: false, placement: .primaryAction) {
        ToolbarIconButton("覚えることを追加", icon: .plus) {
          newText = ""
          operationWorkspaceID = model.currentTeamID
          isAdding = true
        }
      }
    }
    .memoraScreenEntrance()
    .searchable(text: $query, prompt: "記憶を検索")
    .alert("覚えてほしいこと", isPresented: $isAdding) {
      TextField("例: 営業部のマネージャー", text: $newText)
      Button("追加") {
        if operationWorkspaceID != model.currentTeamID || !model.addAIMemory(newText, origin: .told) { failed = true }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("役割、好み、よく出てくる人のことなどを短く書きます。")
    }
    .sheet(item: $editing) { memory in
      AIMemoryEditor(memory: memory)
    }
    .alert("変更できませんでした", isPresented: $failed) {
      Button("閉じる", role: .cancel) {}
    } message: {
      Text("今回の変更は保存していません。空・重複・件数の上限のどれかに当たっていないか確認して、もう一度お試しください。")
    }
    .confirmationDialog("覚えていることをすべて削除しますか？", isPresented: $isConfirmingDeleteAll, titleVisibility: .visible) {
      Button("すべて削除", role: .destructive) {
        if !model.deleteAllAIMemories(in: operationWorkspaceID) { failed = true }
      }
      Button("やめる", role: .cancel) {}
    } message: {
      Text("元に戻せません。過去の会話の履歴は残ります。")
    }
    .onChange(of: model.currentTeamID) {
      editing = nil
      isAdding = false
      isConfirmingDeleteAll = false
      query = ""
    }
  }

  private func memoryRow(_ memory: AIMemory) -> some View {
    Button {
      editing = memory
    } label: {
      VStack(alignment: .leading, spacing: MemoraSpacing.xs) {
        Text(memory.text)
          .font(MemoraTypography.body)
          .foregroundStyle(MemoraPalette.textPrimary)
          .multilineTextAlignment(.leading)
          .fixedSize(horizontal: false, vertical: true)
        Text("\(memory.status.label) · \(memory.updatedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(Locale(identifier: "ja_JP"))))")
          .font(MemoraTypography.metadata)
          .foregroundStyle(MemoraPalette.textSecondary)
      }.frame(minHeight: MemoraSpacing.formDetailContentHeight)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(MemoraRowButtonStyle())
    .accessibilityHint("タップして編集")
    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
      Button("削除", icon: .trash, role: .destructive) {
        if !model.deleteAIMemory(memory) { failed = true }
      }
    }
  }
}
