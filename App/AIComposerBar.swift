import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct AIComposerBar: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @Binding var text: String
  @Binding var attachment: AIAttachment?
  var placeholder: String
  var contextHint = ""
  var isConversation = false
  var offersIdleVoiceInput = true
  var allowsAttachments = true
  /// Keeps the field centered under the tabs when Ask AI has no trailing FAB.
  var balancesLeadingControl = false
  /// Leaves room inside the leading capsule edge when no paperclip sits there.
  var fieldLeadingInset: CGFloat? = nil
  var isBusy = false
  var onStop: (() -> Void)?
  /// Keeps the keyboard up after sending, so a chat can continue.
  var keepsFocusAfterSubmit = false
  /// Focuses the field when it appears, used when Ask AI opens to an empty chat.
  var autofocus = false
  var acceptsExternalFocusRequest = false
  @State private var externalFocusTask: Task<Void, Never>?
  /// Returns true when the send was accepted. Only then does the composer clear
  /// what was typed, so a refused send keeps the text and the attachment.
  var onSubmit: (AIAttachment?) -> Bool
  var focusChanged: ((Bool) -> Void)?
  var interactionChanged: ((Bool) -> Void)?
  var onResearch: (() -> Void)?
  var researchSelected = false
  var mentionInput: ComposerInputState?
  var onMentionMenu: (() -> Void)?
  var removeMention: ((ComposerMention) -> Void)?
  var mentionScope: AIQueryScope = .global
  var dismissMentionMenu: (() -> Void)?
  var recordEditControls: RecordEditControls?
  var collapseState: RootTabScrollState? = nil
  var collapseBackgroundExtension: CGFloat = 0
  @State private var textSelection: TextSelection?
  @State private var fallbackInput = ComposerInputState()
  @State private var isEditorTall = false
  @ScaledMetric(relativeTo: .body) private var editorLineHeight: CGFloat = 24

  @State private var speechInput = SpeechInputService()
  @State private var isAttachmentSheetPresented = false
  @State private var restoresAttachmentFocus = false
  @State private var attachmentFocusOrigin: (workspace: UUID, conversation: UUID)?
  @State private var pendingAttachmentAction: AIComposerAttachmentAction?
  @State private var pendingPasteReading: PasteboardIntake.Reading?
  @State private var isCameraPresented = false
  @State private var capturedPhoto: Data?
  @State private var attachmentImportContext: AIComposerRequestContext?
  @State private var isModelSheetPresented = false
  @State private var startsLiveAfterModelSheet = false
  @State private var restoresModelFocus = false
  @State private var isDictating = false
  @State private var isVoiceConversation = false
  @State private var speechOriginalText = ""
  @State private var dictationOriginalText = ""
  @State private var speechTask: Task<Void, Never>?
  @State private var liveSession: LiveConversationSession?
  @AppStorage("memora.askAI.voiceSpeakerEnabled") private var isSpeakerEnabled = true
  @Environment(\.scenePhase) private var scenePhase
  @State private var isIntegrationsPresented = false
  @State private var isImporterPresented = false
  @State private var isAudioImporterPresented = false
  @State private var isPhotoPickerPresented = false
  @State private var photoItem: PhotosPickerItem?
  @State private var editingPhoto: PhotoEditRequest?
  @State private var importErrorMessage: String?
  @FocusState private var isFieldFocused: Bool
  @Namespace private var controlsNamespace

  struct RecordEditControls {
    var field: Binding<RecordAIEdit.Field>
    var fields: [RecordAIEdit.Field]
    var close: () -> Void
  }

  /// The capsule's height while collapsed; its corners make it fully round.
  /// Scaling the height with the text keeps one line of large Dynamic Type
  /// inside the capsule instead of letting it paint outside.
  @ScaledMetric(relativeTo: .body) private var collapsedHeight: CGFloat = 56
  /// The focused field grows above the controls without replacing its editor.
  @ScaledMetric(relativeTo: .body) private var stackedFieldHeight: CGFloat = 32

  /// Open while typing, or while there is text or an attachment to send.
  private var isExpanded: Bool {
    recordEditControls != nil || isFieldFocused || hasContent || speechInput.isListening || restoresAttachmentFocus || restoresModelFocus
  }

  private var hasLeadingControl: Bool { recordEditControls != nil || allowsAttachments }

  // A waiting draft is not active editing: keep navigation available after blur.
  private var isInteracting: Bool {
    isFieldFocused || speechInput.isListening || isDictating || isVoiceConversation ||
      restoresAttachmentFocus || restoresModelFocus
  }
  private var usesStackedLayout: Bool { isExpanded }

  /// The idle Live waveform is offered only when Live is compiled in.
  private var offersLiveVoiceAction: Bool {
    isConversation && FeatureFlags.isLiveConversationEnabled
  }

  private var offersCollapsedAction: Bool {
    (offersIdleVoiceInput && (!isConversation || offersLiveVoiceAction)) ||
      onStop != nil || isBusy || speechInput.isListening
  }

  private var hasCollapsedTrailingControl: Bool {
    (!isConversation && onResearch != nil) ||
      (isConversation && onResearch != nil && researchSelected) ||
      offersCollapsedAction
  }

  private var offersStackedAction: Bool {
    !isConversation || offersLiveVoiceAction || onStop != nil || isBusy || canSend ||
      speechInput.isListening
  }

  private var cornerRadius: CGFloat {
    usesStackedLayout ? MemoraRadius.composer : collapsedHeight / 2
  }

  private var textField: some View {
    TextField("", text: $text, selection: $textSelection,
      prompt: Text(placeholder).foregroundStyle(memoraAuroraSecondary(auroraActive)), axis: .vertical)
      .font(MemoraTypography.body)
      .lineLimit(AIComposerLayoutPolicy.lines(isExpanded: isExpanded, isTall: isEditorTall,
        lineHeight: editorLineHeight))
      .submitLabel(.send)
      .onSubmit(submit)
      .focused($isFieldFocused)
      .accessibilityLabel(recordEditControls == nil ? "メッセージ" : "AIへの編集指示")
      .accessibilityHint(contextHint)
      .accessibilityIdentifier(recordEditControls == nil ? "ai.composer.input" : "record.aiEdit.instruction")
      .accessibilityHidden(isDictating || isVoiceConversation)
      .padding(.vertical, MemoraSpacing.sm)
      // The field takes the width it needs and grows as text is added; the
      // controls keep their size instead of being pushed out by a long entry.
      .frame(maxWidth: .infinity, alignment: .leading)
      .layoutPriority(1)
      .background {
        ComposerInputObserver(state: mentionInput ?? fallbackInput, isActive: isFieldFocused)
      }
      .onChange(of: model.composerMentionCursorRequest) { _, request in
        guard recordEditControls == nil, let request,
              let range = Range(NSRange(location: request.offset, length: 0), in: text) else { return }
        let inputState = mentionInput ?? fallbackInput
        inputState.placeCursor(at: request.offset)
        // Place the native caret after this text update has reached UIKit.
        DispatchQueue.main.async { inputState.placeCursor(at: request.offset) }
        textSelection = TextSelection(insertionPoint: range.lowerBound)
      }
  }

  var body: some View {
    VStack(spacing: 0) {
      if isConversation && isVoiceConversation, FeatureFlags.isLiveConversationEnabled,
         let liveSession {
        AIChatVoicePanel(isRunning: liveSession.isRunning, status: liveSession.phase.label,
          transcript: liveSession.transcript.isEmpty ? text : liveSession.transcript,
          session: liveSession,
          modelName: LocalVoiceModel.name, attachmentName: attachment?.displayName,
          onRemoveAttachment: { attachment = nil }, isSpeaking: liveSession.isSpeaking,
          isSpeakerEnabled: $isSpeakerEnabled,
          onAttach: { liveSession.pause(); isAttachmentSheetPresented = true },
          onModel: { liveSession.pause(); isModelSheetPresented = true },
          onMicrophone: voiceMicrophone, onStop: { liveSession.interruptResponse() }, onClose: closeVoiceConversation)
          .background { LiveConversationResponseObserver(session: liveSession) }
      }
      VStack(alignment: .leading, spacing: 0) {
        if let removeMention, !model.composerMentions.isEmpty {
          ComposerMentionStrip(mentions: model.composerMentions, scope: mentionScope, remove: removeMention)
            .padding(.horizontal, MemoraSpacing.md)
            .padding(.top, MemoraSpacing.sm)
        }
        if attachment != nil {
          attachmentStrip
            .padding(.horizontal, MemoraSpacing.lg)
            .padding(.top, MemoraSpacing.sm)

          MemoraRowDivider()
            .padding(.horizontal, MemoraSpacing.lg)
            .padding(.top, MemoraSpacing.sm)
        }

        // Keep the native editor mounted while controls move between rows.
        HStack(alignment: .center, spacing: MemoraSpacing.xs) {
          if !usesStackedLayout, hasLeadingControl {
            Color.clear.frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
              .accessibilityHidden(true)
          }

          textField

          if !usesStackedLayout {
            if !isConversation, onResearch != nil {
              researchButton
                .matchedGeometryEffect(id: "research", in: controlsNamespace)
            } else if isConversation, onResearch != nil, researchSelected {
              researchButton
                .transition(.scale(scale: 0.2, anchor: .leading).combined(with: .opacity)
                  .animation(reduceMotion ? nil : .easeOut(duration: 0.25)))
            }
            if offersCollapsedAction {
              actionButton
                .matchedGeometryEffect(id: "action", in: controlsNamespace, properties: isConversation ? [] : .frame)
            }
            if balancesLeadingControl, hasLeadingControl, !hasCollapsedTrailingControl {
              Color.clear
                .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
                .accessibilityHidden(true)
            }
          }
        }
        .padding(.leading, fieldLeadingInset ?? (usesStackedLayout ? MemoraSpacing.lg : MemoraSpacing.sm))
        .padding(.trailing, usesStackedLayout ? MemoraSpacing.lg : MemoraSpacing.sm)
        .padding(.top, usesStackedLayout ? MemoraSpacing.sm : 0)
        .frame(minHeight: usesStackedLayout ? stackedFieldHeight : collapsedHeight)

        if usesStackedLayout {
          HStack(spacing: MemoraSpacing.sm) {
            if hasLeadingControl {
              Color.clear.frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
                .accessibilityHidden(true)
            }
            if isConversation {
              modelButton
            }
            if let controls = recordEditControls {
              recordEditFieldPicker(controls)
            }
            if isEditorTall || AIComposerLayoutPolicy.offersExpansion(for: text) {
              MemoraIconButton(isEditorTall ? "入力欄を小さくする" : "入力欄を広げる",
                icon: isEditorTall ? .chevronDown : .chevronUp) {
                isEditorTall.toggle()
              }
              .accessibilityValue(isEditorTall ? "拡大" : "通常")
            }
            // The spacer owns the row's spare width, so the model chip keeps its natural size.
            Spacer(minLength: MemoraSpacing.sm)
            if !isConversation, onResearch != nil {
              researchButton
                .matchedGeometryEffect(id: "research", in: controlsNamespace)
            } else if isConversation, onResearch != nil {
              researchButton
            }
            if isConversation { dictationButton }
            if offersStackedAction {
              actionButton
                .matchedGeometryEffect(id: "action", in: controlsNamespace, properties: isConversation ? [] : .frame)
            }
          }
          .padding(.leading, MemoraSpacing.lg)
          .padding(.trailing, MemoraSpacing.md)
          .padding(.bottom, MemoraSpacing.sm)
          .transition(isConversation ? .identity : .opacity)
        }
      }
      .background {
        ComposerChromeBackground(
          cornerRadius: cornerRadius,
          extensionWidth: collapseBackgroundExtension,
          collapseState: collapseState
        )
      }
      .overlay(alignment: usesStackedLayout ? .bottomLeading : .leading) {
        if allowsAttachments {
          leadingControl
            .padding(.leading, usesStackedLayout ? MemoraSpacing.lg : MemoraSpacing.sm)
            .padding(.bottom, usesStackedLayout ? MemoraSpacing.sm : 0)
        }
      }
      .opacity(isDictating || isVoiceConversation ? 0 : 1)
      .frame(height: isDictating || isVoiceConversation ? 0 : nil)
      .accessibilityHidden(isDictating || isVoiceConversation)
      .allowsHitTesting(!isDictating && !isVoiceConversation)
      if showsDictationBar {
        dictationBar
      }
    }
    .preservesComposerFocus()
    .animation(reduceMotion ? nil : MemoraMotion.control, value: attachment)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: hasContent)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: isEditorTall)
    // Keyboard movement owns this transition on every tab.
    .animation(nil, value: isExpanded)
    .animation(reduceMotion ? nil : .easeOut(duration: 0.40), value: showsDictationBar)
    .onChange(of: hasContent) { _, hasContent in
      if !hasContent { isEditorTall = false }
    }
    .onChange(of: isFieldFocused) { _, focused in
      focusChanged?(focused)
    }
    .onChange(of: isInteracting, initial: true) { _, interacting in
      interactionChanged?(interacting)
    }
    .onChange(of: model.composerDismissRequests) { _, _ in
      restoresAttachmentFocus = false
      attachmentFocusOrigin = nil
      restoresModelFocus = false
      isFieldFocused = false
    }
    .onChange(of: model.composerFocusRequest, initial: true) { _, request in
      guard acceptsExternalFocusRequest, let request, model.selectedTab == .askAI else { return }
      externalFocusTask?.cancel()
      externalFocusTask = Task { @MainActor in
        try? await Task.sleep(for: .milliseconds(150))
        guard !Task.isCancelled, model.composerFocusRequest == request, model.selectedTab == .askAI else { return }
        model.composerFocusRequest = nil
        isFieldFocused = true
      }
    }
    .task {
      guard autofocus else { return }
      // Give the field a moment to join the window before focusing it.
      try? await Task.sleep(for: .milliseconds(350))
      guard !Task.isCancelled else { return }
      isFieldFocused = true
    }
    .task(id: pendingPasteReading?.changeCount) {
      await attachPastedReading()
    }
    .onDisappear {
      externalFocusTask?.cancel()
      endVoiceInput()
    }
    .onChange(of: model.selectedTab) { _, _ in endVoiceInput() }
    .onChange(of: model.aiConversationID) { _, _ in endVoiceInput() }
    .onChange(of: model.aiWorkspaceGeneration) { _, _ in endVoiceInput() }
    .onChange(of: model.isRestoring) { _, restoring in if restoring { endVoiceInput() } }
    .onChange(of: model.isStoreProtected) { _, protected in if protected { endVoiceInput() } }
    .onChange(of: model.composerDraftFailure) { _, failure in if failure != nil { endVoiceInput() } }
    .onChange(of: scenePhase) { _, phase in
      if phase == .background { endVoiceInput() }
    }
    .onChange(of: isSpeakerEnabled, initial: true) { _, enabled in
      liveSession?.setSpeakerEnabled(enabled)
    }
    .sheet(isPresented: $isAttachmentSheetPresented, onDismiss: {
      let shouldRestore = restoresAttachmentFocus && model.selectedTab == .askAI &&
        attachmentFocusOrigin?.workspace == model.aiWorkspaceGeneration &&
        attachmentFocusOrigin?.conversation == model.aiConversationID &&
        !model.isToolsPresented && !model.isRestoring && !model.isStoreProtected
      restoresAttachmentFocus = false
      attachmentFocusOrigin = nil
      if let action = pendingAttachmentAction {
        pendingAttachmentAction = nil
        performAttachmentAction(action)
      } else if shouldRestore {
        isFieldFocused = true
      }
    }) {
      AIChatAttachmentSheet(researchSelected: researchSelected,
        onResearch: onResearch, onSelect: { pendingAttachmentAction = $0 },
        onPaste: pasteFromClipboard)
    }
    .sheet(isPresented: $isModelSheetPresented, onDismiss: {
      if restoresModelFocus { isFieldFocused = true }
      restoresModelFocus = false
      if startsLiveAfterModelSheet {
        startsLiveAfterModelSheet = false
        startVoiceConversation()
      }
    }) {
      if isVoiceConversation, FeatureFlags.isLiveConversationEnabled, liveSession != nil {
        NavigationStack {
          LocalVoiceModelSetupView {
            startsLiveAfterModelSheet = true
            isModelSheetPresented = false
          }
        }
        .presentationDetents([.medium, .large])
      } else { AIChatModelSheet() }
    }
    .fullScreenCover(isPresented: $isCameraPresented, onDismiss: {
      guard let data = capturedPhoto else { return }
      capturedPhoto = nil
      editingPhoto = PhotoEditRequest(data: data)
    }) {
      CameraCaptureView { data in
        capturedPhoto = data
        isCameraPresented = false
      }
    }
    .fileImporter(
      isPresented: $isImporterPresented,
      allowedContentTypes: [.item],
      allowsMultipleSelection: true
    ) { result in
      importFile(result)
    }
    .fileImporter(
      isPresented: $isAudioImporterPresented,
      allowedContentTypes: [.audio],
      allowsMultipleSelection: true
    ) { result in
      importFile(result)
    }
    .photosPicker(
      isPresented: $isPhotoPickerPresented,
      selection: $photoItem,
      matching: .images
    )
    .onChange(of: photoItem) { _, newItem in
      guard let newItem else { return }
      Task {
        await importPhoto(newItem)
      }
    }
    .sheet(isPresented: $isIntegrationsPresented) {
      NavigationStack {
        ConnectorHubView()
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
              ToolbarIconButton("閉じる", icon: .xmark) { isIntegrationsPresented = false }
            }
          }
      }
    }
    .sheet(item: $editingPhoto) { request in
      PhotoEditorView(source: request.data) { edited in
        let context = attachmentImportContext
        let previous = attachment
        Task {
          do {
            guard let context, context.isCurrent(in: model, scope: mentionScope) else {
              importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
              return
            }
            guard (previous?.files.count ?? 0) < 10 else { importErrorMessage = "添付は10件までです。"; return }
            let file = try await model.importAIPhoto(data: edited, fileExtension: "jpg")
            guard context.isCurrent(in: model, scope: mentionScope), attachment == previous else {
              try? FileManager.default.removeItem(at: file.url); return
            }
            if attachment == nil { attachment = file } else { attachment?.append(file) }
          } catch { importErrorMessage = error.memoraUserMessage }
        }
      }
    }
    .alert("添付できませんでした", isPresented: importErrorPresented) {
      Button("閉じる") { importErrorMessage = nil }
    } message: {
      Text(importErrorMessage ?? "")
    }
    .alert("音声入力を利用できません", isPresented: speechErrorPresented) {
      Button("閉じる") { speechInput.clearError() }
    } message: {
      Text(speechInput.errorMessage ?? "")
    }
  }

  private var attachmentStrip: some View {
    HStack(spacing: MemoraSpacing.sm) {
      let kind = attachment.flatMap { attachment in
        attachment.files.compactMap { MemoraFileKind(fileName: $0.name) ?? MemoraFileKind(fileExtension: $0.url.pathExtension) }.first
      } ?? .text
      MemoraFileIcon(kind: kind, size: 20)
      Text(attachment?.displayName ?? "")
        .lineLimit(1)
      Spacer(minLength: MemoraSpacing.xs)
      MemoraIconButton("添付を外す", icon: .xmark) {
        InteractionFeedback.shared.send(.selection)
        attachment = nil
      }
    }
    .font(MemoraTypography.metadata)
    .foregroundStyle(memoraAuroraSecondary(auroraActive))
  }

  @ViewBuilder
  private var leadingControl: some View {
    if let controls = recordEditControls {
      Button(action: controls.close) {
        Image(icon: .xmark, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.textPrimary)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .background(MemoraPalette.card, in: Circle())
          .contentShape(Circle())
      }
      .buttonStyle(.plain)
      .accessibilityLabel("AI編集を閉じる")
      .accessibilityIdentifier("record.aiEdit.close")
    } else if allowsAttachments {
      attachmentMenu
    }
  }

  @ViewBuilder
  private func recordEditFieldPicker(_ controls: RecordEditControls) -> some View {
    if controls.fields.count > 1 {
      Picker("編集する内容", selection: controls.field) {
        ForEach(controls.fields) { field in Text(field.title).tag(field) }
      }
      .pickerStyle(.menu)
      .tint(MemoraPalette.textPrimary)
      .accessibilityIdentifier("record.aiEdit.field")
    } else {
      Text(controls.field.wrappedValue.title)
        .font(MemoraTypography.secondary)
        .foregroundStyle(memoraAuroraSecondary(auroraActive))
        .accessibilityLabel("編集する内容：\(controls.field.wrappedValue.title)")
    }
  }

  private var attachmentMenu: some View {
    AIComposerAttachmentButton(offersMentions: onMentionMenu != nil,
      usesChatSheet: isConversation, onPresentChatSheet: {
        restoresAttachmentFocus = isFieldFocused
        // Resigning the field can commit Japanese marked text; focus restoration must not compare draft contents.
        attachmentFocusOrigin = isFieldFocused ? (model.aiWorkspaceGeneration, model.aiConversationID) : nil
        isFieldFocused = false
        isAttachmentSheetPresented = true
      }) {
      dismissMentionMenu?()
    } onSelect: { action in
      performAttachmentAction(action)
    }
  }

  private func performAttachmentAction(_ action: AIComposerAttachmentAction) {
    InteractionFeedback.shared.send(.tap)
    switch action {
    case .mention:
      isFieldFocused = true
      onMentionMenu?()
    case .camera:
      attachmentImportContext = AIComposerRequestContext(scope: mentionScope, in: model)
      isCameraPresented = true
    case .integrations: isIntegrationsPresented = true
    case .photo:
      attachmentImportContext = AIComposerRequestContext(scope: mentionScope, in: model)
      isPhotoPickerPresented = true
    case .audio:
      attachmentImportContext = AIComposerRequestContext(scope: mentionScope, in: model)
      isAudioImporterPresented = true
    case .file:
      attachmentImportContext = AIComposerRequestContext(scope: mentionScope, in: model)
      isImporterPresented = true
    }
  }

  private func pasteFromClipboard() {
    guard let context = AIComposerRequestContext(scope: mentionScope, in: model) else {
      importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
      return
    }
    guard (attachment?.files.count ?? 0) < 10 else {
      importErrorMessage = "添付は10件までです。"
      return
    }
    guard let reading = PasteboardIntake.read() else {
      importErrorMessage = "コピーした内容を追加できませんでした。対応しているテキスト、URL、画像をコピーしてからお試しください。"
      return
    }
    attachmentImportContext = context
    pendingPasteReading = reading
  }

  private func attachPastedReading() async {
    guard let reading = pendingPasteReading else { return }
    defer { pendingPasteReading = nil }
    guard let context = attachmentImportContext,
          context.isCurrent(in: model, scope: mentionScope) else {
      importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
      return
    }
    let previous = attachment
    guard (previous?.files.count ?? 0) < 10 else {
      importErrorMessage = "添付は10件までです。"
      return
    }
    let generation = model.aiWorkspaceGeneration
    let conversationID = model.aiConversationID
    let created: AIAttachment
    do {
      if let url = reading.url {
        created = try await ConversationSourceIntake.prepare(url)
      } else if let text = reading.text {
        let data = Data(text.utf8)
        let reference = try await AIAttachmentFiles.shared.write(data, extension: "txt")
        guard let fileURL = try? AIAttachmentFiles.url(reference) else {
          await AIAttachmentFiles.shared.remove([reference])
          throw ProjectSourceFiles.Failure.invalidFile
        }
        created = AIAttachment(id: UUID(), name: reading.title, url: fileURL)
      } else if let imageData = reading.imageData {
        created = try await model.importAIPhoto(data: imageData, fileExtension: "jpg")
      } else {
        importErrorMessage = "コピーした内容を追加できませんでした。対応しているテキスト、URL、画像をコピーしてからお試しください。"
        return
      }
    } catch is CancellationError {
      PasteboardIntake.release(reading)
      return
    } catch {
      PasteboardIntake.release(reading)
      importErrorMessage = error.memoraUserMessage
      return
    }
    guard (previous?.files.count ?? 0) + created.files.count <= 10 else {
      for file in created.files { try? FileManager.default.removeItem(at: file.url) }
      PasteboardIntake.release(reading)
      importErrorMessage = "添付は10件までです。"
      return
    }
    guard context.isCurrent(in: model, scope: mentionScope),
          model.aiWorkspaceGeneration == generation,
          model.currentTeamID == nil,
          model.aiConversationID == conversationID,
          !model.isRestoring, !model.isStoreProtected,
          attachment == previous else {
      for file in created.files { try? FileManager.default.removeItem(at: file.url) }
      PasteboardIntake.release(reading)
      importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
      return
    }
    if attachment == nil { attachment = created } else { attachment?.append(created) }
  }

  @ViewBuilder
  private var researchButton: some View {
    if let onResearch {
      WebSearchPill(isOn: researchSelected, action: {
        InteractionFeedback.shared.send(.selection)
        onResearch()
      })
      .disabled(isBusy || speechInput.isListening)
      .accessibilityLabel("Webで検索")
      .accessibilityValue(researchSelected ? "オン" : "オフ")
      .accessibilityHint("オンにすると、次の質問をWebで検索します。")
    }
  }

  private var actionButton: some View {
    let showsFilledAction = recordEditControls != nil || isConversation || onStop != nil || canSend || isBusy || speechInput.isListening
    return Button {
      if let onStop {
        InteractionFeedback.shared.send(.tap)
        onStop()
      }
      else if canSend {
        submit()
      } else if recordEditControls == nil && !isBusy {
        if isConversation { startVoiceConversation() }
        else { toggleSpeechInput() }
      }
    } label: {
      Group {
        if recordEditControls == nil, onStop == nil, !canSend, !isBusy, !speechInput.isListening {
          Image(icon: isConversation ? .waveform : .mic, size: MemoraIconMetrics.glyph)
        } else {
          MemoraSendGlyph(icon: actionSymbol)
        }
      }
        .foregroundStyle(showsFilledAction ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
        .contentTransition(.opacity)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .background(Circle().fill(showsFilledAction ? MemoraPalette.action : Color.clear))
        .opacity(recordEditControls != nil && !canSend ? 0.35 : 1)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .disabled(onStop == nil && (isBusy || (!canSend && (recordEditControls != nil || model.isRecording))))
    .accessibilityLabel(actionLabel)
    .accessibilityIdentifier(recordEditControls != nil ? "record.aiEdit.generate" : "ai.composer.send")
    .modifier(ComposerTrailingActionOffset(
      state: collapseState,
      extensionWidth: collapseBackgroundExtension
    ))
  }

  private var actionSymbol: MemoraIcon {
    if onStop != nil { return .stopFill }
    if isBusy { return .ellipsis }
    return canSend || recordEditControls != nil ? .arrowUp : .waveform
  }

  private var actionLabel: String {
    if recordEditControls != nil { return "変更案を作成" }
    if onStop != nil { return "回答を停止" }
    if canSend { return "送信" }
    if model.isRecording { return "録音中は音声入力を使用できません" }
    return isConversation ? "音声会話を開始" : speechInput.isListening ? "音声入力を停止" : "音声で入力"
  }

  private var hasContent: Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachment != nil
  }

  private var canSend: Bool {
    hasContent && !isBusy && onStop == nil
  }

  private var importErrorPresented: Binding<Bool> {
    Binding(
      get: { importErrorMessage != nil },
      set: { if !$0 { importErrorMessage = nil } }
    )
  }

  private var speechErrorPresented: Binding<Bool> {
    Binding(
      get: { speechInput.errorMessage != nil },
      set: { if !$0 { speechInput.clearError() } }
    )
  }

  private func toggleSpeechInput() {
    guard !model.isRecording else {
      speechInput.refuse("録音中は音声入力を使用できません。録音を終えてからお試しください。")
      return
    }
    if speechInput.isListening { speechInput.stop(); return }
    speechOriginalText = text
    if isConversation {
      if !isDictating { dictationOriginalText = text }
      isDictating = true
      isFieldFocused = false
    }
    let generation = model.aiWorkspaceGeneration
    let conversationID = model.aiConversationID
    let prefix = speechOriginalText
    speechTask?.cancel()
    speechTask = Task {
      guard !Task.isCancelled else { return }
      await speechInput.toggle { transcript in
        guard generation == model.aiWorkspaceGeneration, conversationID == model.aiConversationID else { return }
        text = prefix + (prefix.isEmpty ? "" : "\n") + transcript
      }
      if speechInput.errorMessage != nil { isDictating = false; isVoiceConversation = false }
    }
  }

  private func startVoiceConversation() {
    guard FeatureFlags.isLiveConversationEnabled else { return }
    guard model.selectedTab == .askAI, model.currentTeamID == nil, !model.isRestoring,
          !model.isStoreProtected, model.composerDraftFailure == nil else { return }
    guard !model.isRecording else {
      speechInput.refuse("録音中はLiveを使用できません。録音を終えてからお試しください。")
      return
    }
    let session = liveSession ?? LiveConversationSession()
    liveSession = session
    session.setSpeakerEnabled(isSpeakerEnabled)
    speechTask?.cancel()
    speechInput.stop()
    model.stopAnswerSpeech()
    isVoiceConversation = true
    isDictating = false
    isFieldFocused = false
    let generation = model.aiWorkspaceGeneration
    let conversationID = model.aiConversationID
    session.validatesContext = {
      model.aiWorkspaceGeneration == generation && model.aiConversationID == conversationID &&
        model.selectedTab == .askAI && !model.isToolsPresented && model.currentTeamID == nil &&
        !model.isRestoring && !model.isStoreProtected && model.composerDraftFailure == nil
    }
    session.onUnsentTranscript = { partial in
      if text.isEmpty { text = partial }
    }
    session.onInterrupt = { id in
      guard model.aiWorkspaceGeneration == generation, model.aiConversationID == conversationID,
            model.aiMessages.last?.id == id else { return }
      model.stopAIChat()
    }
    session.onUtterance = { utterance in
      guard model.aiWorkspaceGeneration == generation, model.aiConversationID == conversationID else { return nil }
      // Existing drafts and explicit attachments need their normal review/prepare flow.
      guard text.isEmpty, attachment == nil, model.composerMentions.isEmpty, !isBusy else {
        if text.isEmpty { text = utterance }
        return nil
      }
      guard model.sendLocalVoiceChat(utterance) else {
        if text.isEmpty { text = utterance }
        return nil
      }
      return model.aiMessages.last.flatMap { $0.role == .assistant ? $0.id : nil }
    }
    guard !hasContent, !model.isAIChatResponding else { session.requireReview(); return }
    guard LocalVoiceModel.isInstalled else {
      isModelSheetPresented = true
      return
    }
    speechTask = Task { await session.start() }
  }

  private func voiceMicrophone() {
    guard FeatureFlags.isLiveConversationEnabled else { return }
    if liveSession?.isRunning == true { liveSession?.pause() }
    else { startVoiceConversation() }
  }

  private func closeVoiceConversation() {
    speechTask?.cancel()
    liveSession?.disconnect()
    isVoiceConversation = false
    isDictating = false
  }

  private func endVoiceInput() {
    startsLiveAfterModelSheet = false
    speechTask?.cancel()
    speechInput.stop()
    liveSession?.disconnect()
    isVoiceConversation = false
    isDictating = false
  }

  private var modelButton: some View {
    Button {
      restoresModelFocus = isFieldFocused
      isFieldFocused = false
      isModelSheetPresented = true
    } label: {
      HStack(spacing: MemoraSpacing.xs) {
        Text(model.askAIModelName)
          .font(MemoraTypography.secondary)
          .lineLimit(1)
          .truncationMode(.tail)
        Image(icon: .chevronDown, size: MemoraIconMetrics.accessory)
      }
      .padding(.horizontal, MemoraSpacing.md)
      // Keep the capsule at its original compact height; the outer frame supplies
      // the 44pt hit target without stretching the label.
      .frame(minHeight: MemoraSpacing.touchTarget)
      .background(MemoraPalette.card, in: Capsule())
      .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("モデルを選択、\(model.askAIModelName)")
    .accessibilityIdentifier("ai.composer.model")
  }

  private var dictationButton: some View {
    Button { toggleSpeechInput() } label: {
      Image(icon: .mic, size: MemoraIconMetrics.glyph)
        .foregroundStyle(MemoraPalette.textPrimary)
        .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
        .background(MemoraPalette.card, in: Circle())
        .contentShape(Circle())
    }
    .buttonStyle(.plain).disabled(isBusy || onStop != nil)
    .accessibilityLabel("音声で入力")
    .accessibilityIdentifier("ai.composer.dictate")
  }

  private var dictationBar: some View {
    HStack(spacing: MemoraSpacing.xs) {
      dictationButton("音声入力をやめる", icon: .xmark) {
        speechTask?.cancel()
        speechInput.stop(); text = dictationOriginalText; isDictating = false
      }
      AIInputWaveform(speechInput: speechInput, color: MemoraPalette.actionLabel)
      dictationButton(speechInput.isListening ? "音声入力を停止" : "音声入力を再開",
        icon: speechInput.isListening ? .stopFill : .mic) {
        if speechInput.isListening { speechInput.stop() }
        else { toggleSpeechInput() }
      }
      Button {
        speechInput.stop(); isDictating = false
        submit()
      } label: {
        MemoraSendGlyph(icon: .arrowUp)
          .foregroundStyle(MemoraPalette.actionLabel)
          .contentShape(Circle())
      }.buttonStyle(.plain).disabled(!canSend).accessibilityLabel("音声入力を送信")
    }
    .padding(MemoraSpacing.sm)
    .memoraGlass(in: Capsule(), tint: MemoraPalette.action, interactive: true, backed: false)
    .transition(reduceMotion ? .opacity
      : .scale(scale: 0.15, anchor: .trailing).combined(with: .opacity))
  }

  private var showsDictationBar: Bool {
    isDictating && !isVoiceConversation
  }

  private func dictationButton(_ title: LocalizedStringKey, icon: MemoraIcon,
                               action: @escaping () -> Void) -> some View {
    let expands = speechInput.isListening && (icon == .mic || icon == .stopFill)
    let expansion = expands && !reduceMotion
      ? CGFloat(0.12 + speechInput.audioLevel * 0.55) : 0
    return Button(action: action) {
      ZStack {
        Circle()
          .fill(MemoraPalette.selection)
          .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
          .scaleEffect(1 + expansion)
          .opacity(expands ? 0.65 : 0)
        Image(icon: icon, size: MemoraIconMetrics.glyph)
          .foregroundStyle(MemoraPalette.actionLabel)
          .scaleEffect(1 + expansion * 0.22)
      }
      .frame(width: MemoraSpacing.touchTarget, height: MemoraSpacing.touchTarget)
      .contentShape(Rectangle())
      .animation(reduceMotion ? nil
        : .interpolatingSpring(stiffness: 120, damping: 15), value: speechInput.audioLevel)
      .animation(reduceMotion ? nil
        : .interpolatingSpring(stiffness: 120, damping: 15), value: speechInput.isListening)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
  }

  private func submit() {
    guard canSend, (mentionInput ?? fallbackInput).snapshot()?.hasMarkedText != true else { return }
    speechTask?.cancel()
    speechInput.stop()
    guard onSubmit(attachment) else { return }
    InteractionFeedback.shared.send(.tap)
    if recordEditControls == nil {
      text = ""
      attachment = nil
    }
    // The Ask AI chat keeps the keyboard up for the next turn; a sheet does not.
    isFieldFocused = keepsFocusAfterSubmit && !isVoiceConversation
  }

  private func importFile(_ result: Result<[URL], any Error>) {
    let generation = model.aiWorkspaceGeneration
    let conversationID = model.aiConversationID
    let previous = attachment
    let context = attachmentImportContext
    Task { @MainActor in
      var created: [AIAttachment] = []
      do {
        let urls = try result.get()
        guard let context, context.isCurrent(in: model, scope: mentionScope) else {
          importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
          return
        }
        let capacity = 10 - (previous?.files.count ?? 0)
        guard !urls.isEmpty, urls.count <= capacity else { importErrorMessage = "添付は10件までです。"; return }
        var combined = previous
        for url in urls {
          try Task.checkCancellation()
          let available = 10 - (combined?.files.count ?? 0)
          let file = try await model.importAIAttachment(from: url, maximumFiles: available)
          created.append(file)
          guard file.files.count <= available else { throw ConversationSourceIntake.Failure.unavailable("添付は10件までです。") }
          if combined == nil { combined = file } else { combined?.append(file) }
        }
        try Task.checkCancellation()
        guard context.isCurrent(in: model, scope: mentionScope),
              model.aiWorkspaceGeneration == generation, model.currentTeamID == nil,
              model.aiConversationID == conversationID,
              !model.isRestoring, !model.isStoreProtected, attachment == previous else {
          for file in created.flatMap(\.files) { try? FileManager.default.removeItem(at: file.url) }
          importErrorMessage = "保存先や入力が変わりました。もう一度選択してください。"
          return
        }
        attachment = combined
      } catch {
        for file in created.flatMap(\.files) { try? FileManager.default.removeItem(at: file.url) }
        importErrorMessage = error.memoraUserMessage
      }
    }
  }

  private func importPhoto(_ item: PhotosPickerItem) async {
    guard let data = try? await item.loadTransferable(type: Data.self) else {
      photoItem = nil
      importErrorMessage = "写真を添付できませんでした。もう一度お試しください。"
      return
    }
    photoItem = nil
    // Crop and adjust before attaching.
    editingPhoto = PhotoEditRequest(data: data)
  }
}

/// Ask AI's Web search control. The globe turns once and a half when the
/// switch changes, and the black pill opens from the globe while it is on.
private struct WebSearchPill: View {
  var isOn: Bool
  var action: () -> Void
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @State private var turns: Double = 0

  var body: some View {
    Button(action: action) {
      HStack(spacing: MemoraSpacing.xs) {
        Image(icon: .gCircle, size: MemoraIconMetrics.glyph)
          .rotationEffect(.degrees(turns))
        if isOn {
          Text("Web")
            .font(MemoraTypography.secondary)
            .fixedSize()
            .transition(.opacity)
        }
      }
      .foregroundStyle(isOn ? MemoraPalette.actionLabel : MemoraPalette.textPrimary)
      .padding(.horizontal, isOn ? MemoraSpacing.sm : 0)
      .frame(minWidth: MemoraSpacing.touchTarget, minHeight: MemoraSpacing.touchTarget)
      .background {
        if isOn {
          Capsule()
            .fill(MemoraPalette.action)
            .transition(.scale(scale: 0.2, anchor: .leading).combined(with: .opacity))
        }
      }
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .animation(reduceMotion ? nil : .easeOut(duration: isOn ? 0.35 : 0.25), value: isOn)
    .onAppear {
      guard isOn, !reduceMotion else { return }
      withAnimation(.easeOut(duration: 0.7)) { turns += 540 }
    }
    .onChange(of: isOn) { _, _ in
      guard !reduceMotion else { return }
      withAnimation(.easeOut(duration: 0.7)) { turns += 540 }
    }
  }
}

/// Keeps the trailing action aligned with the growing background without
/// changing the editor's width or the row's layout.
private struct ComposerTrailingActionOffset: ViewModifier {
  var state: RootTabScrollState?
  var extensionWidth: CGFloat
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  func body(content: Content) -> some View {
    let progress = state?.displayProgress(reduceMotion: reduceMotion) ?? 0
    content.offset(x: extensionWidth * progress)
  }
}
