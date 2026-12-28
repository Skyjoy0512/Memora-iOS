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
  /// The content when the sheet opened, so a finished session can keep the
  /// version it replaced in the page's history. State, not a let: SwiftUI may
  /// re-create the sheet view with the autosaved document, and the session's
  /// starting point must not move with it.
  @State private var originalTitle: String
  @State private var originalBody: String
  @State private var title: String
  @State private var bodyText: String
  @State private var saveError = false
  @State private var draftRestored = false
  @State private var draftBaseline: [String: String]?
  @State private var draftRemovedByCommit = false
  @State private var autosaveTask: Task<Void, Never>?
  @State private var suppressesAutosave = false
  @State private var expectedUpdatedAt: Date
  @State private var lastSavedTitle: String
  @State private var lastSavedBody: String
  @State private var workspaceID: String?
  @State private var workspaceGeneration: UUID?
  @FocusState private var focusedField: Field?
  @FocusState private var pageBodyFocused: Bool

  init(document: MemoraDocument) {
    self.document = document
    let initialBody = document.kind == .slides ? DocumentSlide.outline(of: document.slides) : document.markdown
    _originalTitle = State(initialValue: document.title)
    _originalBody = State(initialValue: initialBody)
    _title = State(initialValue: document.title)
    _bodyText = State(initialValue: initialBody)
    _expectedUpdatedAt = State(initialValue: document.updatedAt)
    _lastSavedTitle = State(initialValue: document.title)
    _lastSavedBody = State(initialValue: initialBody)
  }

  var body: some View {
    NavigationStack {
      MemoraForm {
        Section {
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
        } header: { MemoraFormHeader { Text("タイトル") } }
        Section {
          if isPage {
            MarkdownEditorField(markdown: $bodyText, font: .body, minHeight: 360,
              isFocused: $pageBodyFocused)
              .accessibilityLabel("ページの本文")
          } else {
            TextEditor(text: $bodyText)
              .accessibilityLabel(document.kind == .slides ? "スライドのアウトライン" : "成果物の本文")
              .focused($focusedField, equals: .body)
              .font(.body.monospaced())
              .frame(minHeight: 360)
          }
        } header: {
          MemoraFormHeader {
            Text(document.kind == .slides ? "スライド" : "本文（Markdown）")
          }
        } footer: {
          MemoraFormFooter {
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
      }
      .navigationTitle("\(document.kind.label)を編集")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) {
            suppressesAutosave = true
            autosaveTask?.cancel()
            endEditing()
            cancelsEditing = true
          }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          if isPage {
            if hasPageChanges {
              MinutesConfirmButton("保存") { saveAndDismiss() }
                .disabled(!canSavePage)
            } else {
              MinutesConfirmButton("完了") { finishPage() }
                .disabled(!draftRestored)
            }
          } else {
            MinutesConfirmButton("保存") { saveAndDismiss() }
              .disabled(!hasChanges)
          }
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
        Text("成果物や保存先の状態を確認してください。入力内容はこの画面に残っています。")
      }
    }
    .protectsEditorDraft(key: draftKey,
      fields: draftFields,
      cancels: $cancelsEditing,
      completed: editorCompleted,
      legacyKey: isPage ? legacyPageDraftKey : nil,
      checkpoint: isPage ? $draftBaseline : nil,
      restored: isPage ? $draftRestored : nil,
      rejectsConflictingDrafts: isPage,
      draftRemovedByCommit: isPage ? $draftRemovedByCommit : nil,
      normalizesWhitespaceIn: isPage ? ["title"] : [])
      .onAppear { captureWorkspaceIfNeeded() }
      .onChange(of: title) { _, _ in scheduleAutosave() }
      .onChange(of: bodyText) { _, _ in scheduleAutosave() }
      .onChange(of: focusedField) { _, field in
        if field != nil { suppressesAutosave = false }
        scheduleAutosave()
      }
      .onChange(of: pageBodyFocused) { _, focused in
        if focused { suppressesAutosave = false }
        scheduleAutosave()
      }
      .onChange(of: draftRestored) { _, ready in if ready { scheduleAutosave() } }
      .onDisappear {
        autosaveTask?.cancel()
        autosaveTask = nil
      }
  }

  private var isPage: Bool { document.isPage == true }

  /// Pages keep one draft key for their whole lifetime, so an autosave can move
  /// the baseline without leaving the old `updatedAt` copy behind.
  private var draftKey: String {
    let workspace = model.currentTeamID ?? "personal"
    if isPage { return "editor.\(workspace).page.\(document.id)" }
    return "editor.\(workspace).document.\(document.id).\(document.updatedAt.timeIntervalSince1970)"
  }

  /// The key older builds used for a page draft. It is read once, before an
  /// autosave can move `updatedAt`, and moved to the stable key only when its
  /// baseline still matches this page.
  private var legacyPageDraftKey: String? {
    guard isPage else { return nil }
    let workspace = model.currentTeamID ?? "personal"
    return "editor.\(workspace).document.\(document.id).\(document.updatedAt.timeIntervalSince1970)"
  }

  private var draftFields: [EditorDraftField] {
    [
      EditorDraftField("title", $title),
      EditorDraftField("body", $bodyText)
    ]
  }

  private var hasChanges: Bool {
    if isPage { return hasPageChanges }
    return title.trimmingCharacters(in: .whitespacesAndNewlines) != document.title.trimmingCharacters(in: .whitespacesAndNewlines)
      || bodyText != (document.kind == .slides ? DocumentSlide.outline(of: document.slides) : document.markdown)
  }

  private var hasPageChanges: Bool {
    title.trimmingCharacters(in: .whitespacesAndNewlines) != lastSavedTitle.trimmingCharacters(in: .whitespacesAndNewlines)
      || bodyText != lastSavedBody
  }

  /// Explicit Page Save and autosave publish through this guard: the draft must
  /// be restored, the captured workspace/generation must still match, the local
  /// store must be writable, and the record version must be the one this editor
  /// last committed. Save stays disabled until every check passes.
  private var canSavePage: Bool {
    guard isPage, draftRestored, !editorCompleted else { return false }
    guard let workspaceGeneration else { return false }
    return model.currentTeamID == workspaceID
      && model.currentTeamID == nil
      && model.aiWorkspaceGeneration == workspaceGeneration
      && !model.isRestoring
      && model.document(id: document.id)?.updatedAt == expectedUpdatedAt
      && model.isStoreWritable()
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

  private func saveAndDismiss() {
    autosaveTask?.cancel()
    endEditing()
    if saveDocument() { editorCompleted = true; dismiss() }
    else { saveError = true }
  }

  /// Done appears after the autosave has committed every edit. Resigning can
  /// still commit marked text into one more edit, which goes through the same
  /// guarded save instead of being dropped.
  private func finishPage() {
    suppressesAutosave = true
    autosaveTask?.cancel()
    endEditing()
    if hasPageChanges {
      guard saveDocument() else {
        suppressesAutosave = false
        saveError = true
        return
      }
    }
    checkpointPageHistory()
    editorCompleted = true
    dismiss()
  }

  private func saveDocument() -> Bool {
    if isPage {
      guard canSavePage else { return false }
      let removingDraft = draftKey
      guard model.updateDocument(document.id, title: title, body: bodyText,
                                  expectedUpdatedAt: expectedUpdatedAt, removingDraft: removingDraft) else { return false }
      draftRemovedByCommit = true
      discardInlineDraft()
      checkpointPageHistory()
      if let saved = model.document(id: document.id) {
        expectedUpdatedAt = saved.updatedAt
        lastSavedTitle = saved.title
        lastSavedBody = saved.kind == .slides ? DocumentSlide.outline(of: saved.slides) : saved.markdown
      }
      return true
    }
    guard model.updateDocument(document.id, title: title, body: bodyText,
                               expectedUpdatedAt: document.updatedAt) else { return false }
    discardInlineDraft()
    return true
  }

  /// The reading screen keeps its own draft of the same body. A save here is
  /// newer than anything that draft could restore, so it must not be replayed
  /// over this text when the document is opened again.
  private func discardInlineDraft() {
    DraftStore.clear("document.\(document.id).body")
  }

  /// Keeps the content this session started from once it is really replaced.
  /// Autosave alone never adds a revision, so a long edit is one entry, not one
  /// per keystroke.
  private func checkpointPageHistory() {
    guard isPage else { return }
    let titleChanged = originalTitle.trimmingCharacters(in: .whitespacesAndNewlines)
      != title.trimmingCharacters(in: .whitespacesAndNewlines)
    guard titleChanged || originalBody != bodyText else { return }
    _ = model.checkpointPage(document.id, revision: DocumentPageRevision(
      title: originalTitle, markdown: originalBody, savedAt: document.updatedAt))
  }

  private func captureWorkspaceIfNeeded() {
    guard workspaceGeneration == nil else { return }
    workspaceID = model.currentTeamID
    workspaceGeneration = model.aiWorkspaceGeneration
  }

  private func scheduleAutosave() {
    guard isPage, draftRestored, !editorCompleted, !suppressesAutosave else { return }
    autosaveTask?.cancel()
    autosaveTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(700))
      guard !Task.isCancelled else { return }
      autosavePageIfReady()
    }
  }

  /// Runs only after the draft has been restored and the committed body has
  /// settled. The workspace, record version and writable guards are checked
  /// again here, immediately before the write.
  private func autosavePageIfReady() {
    guard canSavePage, !suppressesAutosave,
          focusedField != .title, hasPageChanges else { return }
    let removingDraft = draftKey
    guard model.updateDocument(document.id, title: title, body: bodyText,
                               expectedUpdatedAt: expectedUpdatedAt, removingDraft: removingDraft),
          let saved = model.document(id: document.id) else { return }
    draftRemovedByCommit = true
    discardInlineDraft()
    expectedUpdatedAt = saved.updatedAt
    lastSavedTitle = saved.title
    lastSavedBody = saved.kind == .slides ? DocumentSlide.outline(of: saved.slides) : saved.markdown
    draftBaseline = draftSnapshot(title: saved.title, body: lastSavedBody)
  }

  private func draftSnapshot(title: String, body: String) -> [String: String] {
    EditorDraftProtection.snapshot(of: [
      EditorDraftField("title", .constant(title)),
      EditorDraftField("body", .constant(body))
    ])
  }

  private enum Field: Hashable { case title, body }
}
