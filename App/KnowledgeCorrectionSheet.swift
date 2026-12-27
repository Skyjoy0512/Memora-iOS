import SwiftUI

/// Correcting a piece of knowledge keeps its evidence and its history; it marks
/// the value as the person's own so a later pass only proposes a change.
struct KnowledgeCorrectionSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var item: KnowledgeItem
  @State private var text: String
  @State private var isSaving = false
  @State private var failure: String?

  init(item: KnowledgeItem) {
    self.item = item
    _text = State(initialValue: item.currentValue)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
          TextEditor(text: $text)
            .font(MemoraTypography.body)
            .frame(minHeight: 180)
            .accessibilityLabel("項目の内容")
        } footer: {
          MemoraFormFooter {
          Text("記録は変更しません。この項目の内容だけを直します。")
            .font(MemoraTypography.metadata)

          }
        }
      }
      .navigationTitle("編集")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { dismiss() }
            .disabled(isSaving)
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存") { save() }
            .disabled(isSaving || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
      }
      .alert("変更できませんでした", isPresented: Binding(
        get: { failure != nil }, set: { if !$0 { failure = nil } }
      )) {
        Button("閉じる", role: .cancel) { failure = nil }
      } message: {
        Text(failure ?? "")
      }
      .interactiveDismissDisabled(isSaving)
    }
  }

  private func save() {
    guard !isSaving else { return }
    let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty else { return }
    isSaving = true
    Task {
      let stored = await model.correctKnowledge(item.id, value: value)
      isSaving = false
      if stored { dismiss() } else { failure = "保存できませんでした。空き容量を確認してください。" }
    }
  }
}
