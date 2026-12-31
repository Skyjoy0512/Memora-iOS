import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

extension AIComposerBar {
  @ViewBuilder
  var researchButton: some View {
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

  var actionButton: some View {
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

  var actionSymbol: MemoraIcon {
    if onStop != nil { return .stopFill }
    if isBusy { return .ellipsis }
    return canSend || recordEditControls != nil ? .arrowUp : .waveform
  }

  var actionLabel: String {
    if recordEditControls != nil { return "変更案を作成" }
    if onStop != nil { return "回答を停止" }
    if canSend { return "送信" }
    if model.isRecording { return "録音中は音声入力を使用できません" }
    return isConversation ? "音声会話を開始" : speechInput.isListening ? "音声入力を停止" : "音声で入力"
  }

  var hasContent: Bool {
    !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || attachment != nil
  }

  var canSend: Bool {
    hasContent && !isBusy && onStop == nil
  }

  var importErrorPresented: Binding<Bool> {
    Binding(
      get: { importErrorMessage != nil },
      set: { if !$0 { importErrorMessage = nil } }
    )
  }

  var speechErrorPresented: Binding<Bool> {
    Binding(
      get: { speechInput.errorMessage != nil },
      set: { if !$0 { speechInput.clearError() } }
    )
  }

  func toggleSpeechInput() {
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

  func startVoiceConversation() {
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

  func voiceMicrophone() {
    guard FeatureFlags.isLiveConversationEnabled else { return }
    if liveSession?.isRunning == true { liveSession?.pause() }
    else { startVoiceConversation() }
  }

  func closeVoiceConversation() {
    speechTask?.cancel()
    liveSession?.disconnect()
    isVoiceConversation = false
    isDictating = false
  }

  func endVoiceInput() {
    startsLiveAfterModelSheet = false
    speechTask?.cancel()
    speechInput.stop()
    liveSession?.disconnect()
    isVoiceConversation = false
    isDictating = false
  }

  var modelButton: some View {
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

  var dictationButton: some View {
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

  var dictationBar: some View {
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

  var showsDictationBar: Bool {
    isDictating && !isVoiceConversation
  }

  func dictationButton(_ title: LocalizedStringKey, icon: MemoraIcon,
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

  func submit() {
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

  func importFile(_ result: Result<[URL], any Error>) {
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

  func importPhoto(_ item: PhotosPickerItem) async {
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
