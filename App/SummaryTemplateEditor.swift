import SwiftUI

/// Writes or edits one of the person's own summary instructions, in their own
/// words, and tries it on a real note before it is saved.
struct SummaryTemplateEditor: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @State private var cancelsEditing = false
  @State private var editorCompleted = false
  @State private var template: SummaryMarketTemplate
  @State private var saveError = false
  @State private var folderID: UUID?
  @State private var trial: Trial = .idle
  @State private var trialTask: Task<Void, Never>?
  @State private var editTask: Task<Void, Never>?
  @State private var promptBeforeEdit: String?
  @State private var editFailure: String?
  @FocusState private var isPromptFocused: Bool
  private let trialNoteID: UUID?

  private enum Trial: Equatable {
    case idle, running, failed(String)
    case done(markdown: String, note: String, prompt: String)
  }

  /// `trialNoteID` is the note the editor was opened from, if any.
  init(template: SummaryMarketTemplate, trialNoteID: UUID? = nil) {
    self.trialNoteID = trialNoteID
    var template = template
    // A template saved with sections opens as the equivalent prompt.
    if !template.usesPrompt, !template.sections.isEmpty {
      var lines = ["次の見出しでまとめてください: " + template.sections.joined(separator: "、")]
      if !template.focus.isEmpty { lines.append(template.focus) }
      template.prompt = lines.joined(separator: "\n")
    }
    _template = State(initialValue: template)
    _folderID = State(initialValue: SummaryFolderTemplate.folderID(for: template.id))
  }

  /// Starting points, for a blank page.
  private static let examples: [(title: String, prompt: String)] = [
    ("上司への報告", "上司に送る文にしてください。\nはじめに結論を3行で。\n次に、決まったことと理由。\n最後に、上司に決めてほしいこと。"),
    ("商談のメモ", "商談のメモにしてください。\nお客さんの困りごと、予算、決める人、始める時期、ほかに比べている会社、次にすることの順に、1〜2行ずつ。\n話に出ていない項目は「不明」と書いてください。"),
    ("3行まとめ", "会議の内容を3行だけでまとめてください。1行目は結論、2行目は理由、3行目は次にやること。"),
    ("議事録（社内提出用）", "社内提出用の議事録にしてください。日時・参加者・議題・決定事項・保留事項・次回までの宿題の見出しで、です・ます調で書いてください。")
  ]

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: MemoraSpacing.xxl) {
          TextField("名前（例：上司への報告）", text: $template.title, axis: .vertical)
            .memoraCalmTitle(28)
            .foregroundStyle(MemoraPalette.textPrimary)
            .accessibilityIdentifier("summary.instruction.title")
          instruction
          trialSection
          useSection
        }
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
      }
      .scrollDismissesKeyboard(.interactively)
      .background(MemoraPalette.background)
      .navigationTitle("要約の指示")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
          ToolbarIconButton("やめる", icon: .xmark) { cancelsEditing = true }
        }
        ToolbarActionItem(usesSystemBackground: false, placement: .confirmationAction) {
          MinutesConfirmButton("保存", action: save)
            .disabled(!canSave)
        }
      }
      .alert("保存できませんでした", isPresented: $saveError) {
        Button("編集を続ける", role: .cancel) {}
      } message: { Text("入力内容はこの画面に残っています。保存先を確認して、もう一度お試しください。") }
      .onAppear {
        if template.prompt.isEmpty { isPromptFocused = true }
      }
      .onDisappear {
        trialTask?.cancel()
        editTask?.cancel()
      }
    }
    .protectsEditorDraft(key: "editor.\(model.currentTeamID ?? "personal").template.\(model.customTemplates.contains { $0.id == template.id } ? template.id : "new")",
      fields: [
        EditorDraftField("title", $template.title),
        EditorDraftField("prompt", $template.prompt),
        EditorDraftField("symbol", $template.symbol),
        EditorDraftField("actions", $template.includesActions)
      ], cancels: $cancelsEditing, completed: editorCompleted)
  }

  // MARK: - The instruction

  private var instruction: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      heading("どうまとめるか")
      TextField("例：はじめに結論を3行で。次に、決まったことと理由。", text: $template.prompt, axis: .vertical)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .lineLimit(4...16)
        .focused($isPromptFocused)
        .disabled(editTask != nil)
        .padding(MemoraSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .memoraCard()
        .accessibilityIdentifier("summary.instruction.text")
      FlowLayout(spacing: MemoraSpacing.sm, lineSpacing: MemoraSpacing.sm) {
        Menu {
          ForEach(Self.examples, id: \.title) { example in
            Button(example.title) {
              promptBeforeEdit = template.prompt.isEmpty ? nil : template.prompt
              template.prompt = example.prompt
              if template.title.trimmingCharacters(in: .whitespaces).isEmpty { template.title = example.title }
            }
          }
        } label: { chip("例を見る") }
        if template.usesPrompt {
          Button { edit(.shorten) } label: { chip("短くする") }
          Button { edit(.tidy) } label: { chip("整える") }
        }
        if let previous = promptBeforeEdit {
          Button {
            template.prompt = previous
            promptBeforeEdit = nil
          } label: { chip("元に戻す") }
        }
      }
      .buttonStyle(.plain)
      .disabled(editTask != nil)
      if editTask != nil {
        MemoraLoadingLabel(label: "書き直しています")
      } else if let editFailure {
        note(editFailure)
      }
    }
  }

  private func edit(_ kind: MemoraModel.SummaryInstructionEdit) {
    isPromptFocused = false
    editFailure = nil
    let original = template.prompt
    editTask = Task {
      let result = await model.editSummaryInstruction(original, kind)
      defer { editTask = nil }
      guard !Task.isCancelled, template.prompt == original else { return }
      switch result {
      case .success(let text):
        promptBeforeEdit = original
        template.prompt = text
      case .failure(let failure):
        editFailure = failure.message
      }
    }
  }

  // MARK: - Trying it

  private var trialSection: some View {
    let note = model.summaryTrialNote(preferred: trialNoteID)
    return VStack(alignment: .leading, spacing: MemoraSpacing.md) {
      heading("ためす")
      if let note {
        switch trial {
        case .idle, .failed:
          self.note("「\(note.displayTitle)」で作ってみます。ノートは変わりません。")
          if case .failed(let message) = trial { self.note(message) }
        case .running:
          HStack(spacing: MemoraSpacing.sm) {
            MemoraSpinner()
            Text("「\(note.displayTitle)」で作っています")
              .font(MemoraTypography.secondary)
              .foregroundStyle(MemoraPalette.textSecondary)
          }
        case .done(let markdown, let title, let prompt):
          self.note("「\(title)」で作った結果")
          MarkdownDocumentView(markdown: markdown)
            .padding(MemoraSpacing.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .memoraCard()
            .accessibilityIdentifier("summary.instruction.result")
          if prompt != template.prompt { self.note("指示を変えたので、この結果は前の指示のものです。") }
        }
        if let destination { self.note("\(destination)へ、このノートを送ります。") }
        Button {
          trial == .running ? stopTrial() : startTrial(note)
        } label: {
          Text(trial == .running ? "止める" : destination == nil ? "ためす" : "送信してためす").frame(maxWidth: .infinity)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: 48))
        .disabled(!template.usesPrompt || editTask != nil || !canTry(note))
        .accessibilityIdentifier("summary.instruction.try")
        if !canTry(note) { self.note("このノートはAIに送らない設定です。") }
      } else {
        self.note("文字起こしのあるノートができると、ここでためせます。")
      }
    }
  }

  private func startTrial(_ note: Meeting) {
    isPromptFocused = false
    trial = .running
    let candidate = prepared()
    let title = note.displayTitle
    let prompt = template.prompt
    trialTask = Task {
      let result = await model.trySummaryInstruction(candidate, on: note.id)
      guard !Task.isCancelled else { return }
      switch result {
      case .success(let markdown): trial = .done(markdown: markdown, note: title, prompt: prompt)
      case .failure(let failure): trial = failure == .cancelled ? .idle : .failed(failure.message)
      }
    }
  }

  private func stopTrial() {
    trialTask?.cancel()
    trialTask = nil
    trial = .idle
  }

  /// Where the note goes when the AI is not on this iPhone.
  private var destination: String? {
    let configuration = model.summaryConfiguration(for: model.defaultSummaryEngineChoice)
    let engine = AIEngineService.effectiveEngine(configuration.engine)
    return engine == .cloud || engine == .memora ? configuration.llm.summaryDestination : nil
  }

  private func canTry(_ note: Meeting) -> Bool {
    destination == nil || RecordAccessPolicy.allowsSummarySubmission(note.effectivePrivacy)
  }

  // MARK: - Where it is used

  private var useSection: some View {
    VStack(spacing: 0) {
      MemoraMenuPicker(title: "使うフォルダ", selection: $folderID,
        options: [MemoraMenuPickerOption(value: nil as UUID?, title: "決めない")]
          + model.spaces.map { MemoraMenuPickerOption(value: Optional($0.id), title: $0.name) },
        identifier: "summary.instruction.folder")
      MemoraRowDivider()
      Toggle("タスクも作る", isOn: $template.includesActions)
        .font(MemoraTypography.body)
        .foregroundStyle(MemoraPalette.textPrimary)
        .tint(MemoraPalette.switchOn)
        .frame(minHeight: 52)
    }
    .padding(.horizontal, MemoraSpacing.lg)
    .memoraCard()
  }

  private func heading(_ text: String) -> some View {
    Text(text)
      .font(MemoraTypography.rowTitle)
      .foregroundStyle(MemoraPalette.textPrimary)
      .accessibilityAddTraits(.isHeader)
  }

  private func note(_ text: String) -> some View {
    Text(text)
      .font(MemoraTypography.secondary)
      .foregroundStyle(MemoraPalette.textSecondary)
      .fixedSize(horizontal: false, vertical: true)
  }

  private func chip(_ text: String) -> some View {
    Text(text)
      .font(MemoraTypography.secondary.weight(.semibold))
      .foregroundStyle(MemoraPalette.textPrimary)
      .padding(.horizontal, MemoraSpacing.lg)
      .frame(minHeight: MemoraSpacing.touchTarget)
      .background(MemoraPalette.selection, in: Capsule())
      .contentShape(Capsule())
  }

  private var canSave: Bool {
    !template.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && template.usesPrompt
  }

  private func prepared() -> SummaryMarketTemplate {
    var template = template
    template.title = template.title.trimmingCharacters(in: .whitespacesAndNewlines)
    template.prompt = template.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
    // The instruction now says how to write it; old sections would only confuse.
    template.sections = []
    template.focus = ""
    template.detail = String(template.prompt.replacingOccurrences(of: "\n", with: " ").prefix(60))
    if template.title.isEmpty { template.title = "要約の指示" }
    template.lead = template.title
    template.isCustom = true
    return template
  }

  private func save() {
    let saved = prepared()
    guard model.saveCustomTemplate(saved) else { saveError = true; return }
    SummaryFolderTemplate.set(saved.id, for: folderID)
    editorCompleted = true
    dismiss()
  }
}
