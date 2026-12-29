import SwiftUI

struct RecordAIEditSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  var request: RecordAIEdit
  var previewProposal: String?
  var onSave: () -> Void

  @State private var proposal: String?
  @State private var status: String?
  @State private var isGenerating = true

  init(request: RecordAIEdit, previewProposal: String? = nil, onSave: @escaping () -> Void) {
    self.request = request
    self.previewProposal = previewProposal
    self.onSave = onSave
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        if isGenerating {
          MemoraLoadingLabel(label: "変更案を作成中…", immediate: true)
        }
        if let status {
          Text(status)
            .font(MemoraTypography.metadata)
            .foregroundStyle(MemoraPalette.textSecondary)
        }
        if let proposal {
          if !request.original.isEmpty {
            Section {
              DisclosureGroup("変更前の\(request.field.title)") {
                MarkdownDocumentView(markdown: request.original)
              }
              .font(MemoraTypography.body)
            }
          }
          Section {
            MarkdownDocumentView(markdown: proposal)
              .padding(MemoraSpacing.lg)
              .frame(maxWidth: .infinity, alignment: .leading)
              .memoraTone(.suna)
              .listRowInsets(EdgeInsets())
              .listRowBackground(Color.clear)
              .accessibilityIdentifier("record.aiEdit.proposal")
          } header: { MemoraFormHeader { Text("新しい\(request.field.title)") } }
        }
      }
      .navigationTitle("変更案")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton(isGenerating ? "変更案の作成を停止" : "閉じる", icon: .xmark) { dismiss() }
        }
        if proposal != nil {
          ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
            MinutesConfirmButton("変更を保存") { save() }
              .accessibilityIdentifier("record.aiEdit.save")
          }
        }
      }
    }
    .task {
      if let previewProposal {
        proposal = previewProposal
        isGenerating = false
        return
      }
      let result = await request.propose(in: model)
      guard !Task.isCancelled else { return }
      isGenerating = false
      switch result {
      case .answer(let text) where text == request.original.trimmingCharacters(in: .whitespacesAndNewlines):
        status = "本文に変更はありませんでした。"
      case .answer(let text):
        proposal = text
      case .failure(let failure):
        status = failure == .cancelled ? AIAnswerFailure.contextChanged.message : failure.message
      }
    }
  }

  private func save() {
    guard let proposal else { return }
    guard model.applyRecordAIEdit(request, replacement: proposal) else {
      status = "保存できませんでした。記録や下書きの状態を確認し、変更案を作り直してください。"
      return
    }
    dismiss()
    onSave()
  }
}
