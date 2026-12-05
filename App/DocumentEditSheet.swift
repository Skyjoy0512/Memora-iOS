import SwiftUI
import UIKit

/// Edits a document's title and body. Slides are edited as an outline: `# `
/// starts a slide, `- ` adds a point and `> ` a speaker note. A hand-made page
/// uses the shared Markdown editor so its formatting toolbar, IME marked text
/// and Dynamic Type behave like the other note editors.
struct DocumentEditSheet: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var cancelsEditing = false
  @State private var editorCompleted = false
  var document: MemoraDocument
  @State private var title: String
  @State private var bodyText: String
  @State private var saveError = false
  @FocusState private var focusedField: Field?
  @FocusState private var pageBodyFocused: Bool

  init(document: MemoraDocument) {
    self.document = document
    _title = State(initialValue: document.title)
    _bodyText = State(initialValue: document.kind == .slides
      ? DocumentSlide.outline(of: document.slides)
      : document.markdown)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section("タイトル") {
          TextField("タイトル", text: $title)
            .focused($focusedField, equals: .title)
            .submitLabel(.next)
            .onSubmit {
              if isPage {
                focusedField = nil
                pageBodyFocused = true
              } else {
                focusedField = .body
              }
            }
        }
        Section {
          if isPage {
            MarkdownEditorField(markdown: $bodyText, font: .body, minHeight: 360,
              isFocused: $pageBodyFocused)
              .accessibilityLabel("ページの本文")
          } else {
            TextEditor(text: $bodyText)
              .accessibilityLabel(document.kind == .slides ? "スライドのアウトライン" : "資料の本文")
              .focused($focusedField, equals: .body)
              .font(.body.monospaced())
              .frame(minHeight: 360)
          }
        } header: {
          Text(document.kind == .slides ? "スライド" : "本文（Markdown）")
        } footer: {
          if !isPage {
            if document.companyTemplateID != nil {
              Text("ここでの編集は本文に保存されます。会社ファイルへの再差込は未対応のため、生成済みファイルは編集前のまま保持します。")
            }
            if document.kind == .slides {
              Text("「# 」で新しいスライド、「- 」で要点、「> 」で話すメモになります。")
            }
          }
        }
      }
      .navigationTitle("\(document.kind.label)を編集")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          ToolbarIconButton("キャンセル", icon: .xmark) {
            endEditing()
            cancelsEditing = true
          }
        }
        ToolbarItem(placement: .confirmationAction) {
          ToolbarIconButton("保存", icon: .checkmark) {
            endEditing()
            if model.updateDocument(document.id, title: title, body: bodyText, expectedUpdatedAt: document.updatedAt) { editorCompleted = true; dismiss() }
            else { saveError = true }
          }
          .disabled(!hasChanges)
        }
        if !isPage || focusedField == .title {
          ToolbarItemGroup(placement: .keyboard) {
            Spacer()
            Button("完了") { endEditing() }
          }
        }
      }
      .alert("保存できませんでした", isPresented: $saveError) {
        Button("閉じる", role: .cancel) {}
      } message: {
        Text("資料や保存先の状態を確認してください。入力内容はこの画面に残っています。")
      }
    }
    .protectsEditorDraft(key: "editor.\(model.currentTeamID ?? "personal").document.\(document.id).\(document.updatedAt.timeIntervalSince1970)",
      fields: [
        EditorDraftField("title", $title),
        EditorDraftField("body", $bodyText)
      ], cancels: $cancelsEditing, completed: editorCompleted)
  }

  private var isPage: Bool { document.isPage == true }

  private var hasChanges: Bool {
    title.trimmingCharacters(in: .whitespacesAndNewlines) != document.title.trimmingCharacters(in: .whitespacesAndNewlines)
      || bodyText != (document.kind == .slides ? DocumentSlide.outline(of: document.slides) : document.markdown)
  }

  /// Ends native editing before a toolbar action reads the binding. The page
  /// editor commits marked text when the text view resigns, so finish that
  /// synchronously instead of adding a delayed save.
  private func endEditing() {
    focusedField = nil
    pageBodyFocused = false
    if isPage {
      UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
  }

  private enum Field: Hashable { case title, body }
}
