import Foundation

// Ask AI: the chat transcript and answers grounded in relevant records.
extension MemoraModel {
  /// A new chat turn always brings the chat side to the front of Ask AI.
  func showChatSide() {
    UserDefaults.standard.set(false, forKey: "memora.askAI.workMode")
  }

  /// Navigation never starts a conversation. Only the explicit new-chat action does.
  func didChangeTab(from previous: RootTab) {
    if previous == .askAI, selectedTab != .askAI {
      persistActiveAIConversation()
      // A reading belongs to the screen it was started from, so leaving Ask AI
      // does not leave a voice talking from a screen that is gone.
      stopAnswerSpeech()
    }
  }

  func startNewAIChat() {
    // An agent waiting on an approval card would never resume otherwise.
    resolveAgentApproval(false)
    resolveAgentQuestions(nil)
    stopAnswerSpeech()
    BridgeCancellationRegistry.shared.mark(operationID: aiChatRequestID?.uuidString, reason: .superseded)
    aiChatTask?.cancel()
    aiChatTask = nil
    aiChatRequestID = nil
    aiMessages = []
    aiPersonScopeID = nil
    aiConversationID = UUID()
    agentToolCallCounts = [:]
    agentPluginPolicies = [:]
    agentPresentationEvidence = [:]
    approvedAgentTaskDrafts = [:]
    agentBlockedExternalTools = [:]
    isAIChatResponding = false
    pendingResearchAnnouncementIDs = []
    persistActiveAIConversation()
  }

  /// Stops the answer being written. The request is let go first, so a result
  /// that still arrives is treated as stale and never fills the message in.
  func stopAIChat() {
    guard isAIChatResponding else { return }
    BridgeCancellationRegistry.shared.mark(operationID: aiChatRequestID?.uuidString, reason: .userCancelled)
    aiChatRequestID = nil
    aiChatTask?.cancel()
    aiChatTask = nil
    // An agent paused on an approval card is declined, so it does not resume.
    resolveAgentApproval(false)
    resolveAgentQuestions(nil)
    if let index = aiMessages.lastIndex(where: { $0.role == .assistant && $0.isThinking }) {
      settleTraceSteps(at: index, as: .declined)
      aiMessages[index].isThinking = false
      aiMessages[index].finishedAt = .now
      let timedOut = aiMessages[index].webResearchReportIDs.last
        .flatMap { webResearch(id: $0)?.interruptionReason == .timedOut } == true
      if timedOut {
        aiMessages[index].wasStopped = false
        aiMessages[index].text = interruptedResearchMessage(.timedOut)
      } else {
        aiMessages[index].wasStopped = true
        if aiMessages[index].text.isEmpty {
          aiMessages[index].text = "ここで止めました"
        } else {
          aiMessages[index].text = NativeAIInterface.response(aiMessages[index].text).markdown
        }
      }
      let stopped = aiMessages[index]
      let question = aiMessages.last(where: { $0.role == .user })?.text ?? ""
      if !question.isEmpty {
        saveAIExchange(question: question, answer: stopped.text,
          scopeLabel: stopped.details?.scopeLabel ?? "すべての記録",
          engineLabel: stopped.details?.engineLabel ?? "停止",
          modelLabel: stopped.details?.modelLabel, recordFeedback: false)
      }
    }
    isAIChatResponding = false
    persistActiveAIConversation()
  }

  /// Finishes whatever trace steps were still running when the reply settled.
  func settleTraceSteps(at index: Int, as state: AgentStep.State) {
    for step in aiMessages[index].agentSteps.indices where aiMessages[index].agentSteps[step].state == .running {
      aiMessages[index].agentSteps[step].state = state
    }
  }

  /// Whether the reply can be asked for again: the latest one, as long as it
  /// changed nothing — re-running it could repeat a change already made.
  func canRetryAIAnswer(_ messageID: UUID) -> Bool {
    guard !isAIChatResponding,
          let last = aiMessages.last, last.id == messageID, last.role == .assistant,
          !last.didChangeData, !last.hasUnconfirmedDataChange else { return false }
    return aiMessages.dropLast().last?.role == .user && aiMessages.dropLast().last?.attachment == nil
  }

  /// Asks the latest question again, replacing its answer.
  func retryAIAnswer(_ messageID: UUID) {
    guard canRetryAIAnswer(messageID) else { return }
    let question = aiMessages[aiMessages.count - 2].text
    let plugins = aiMessages[aiMessages.count - 2].pluginIDs
    aiMessages.removeLast(2)
    sendAIChat(question, pluginIDs: plugins)
  }

  /// Sends the kept question again after a failure with the conditions of the
  /// original send. Returns a reason when the turn cannot be retried; a failed
  /// start leaves both turns in the transcript.
  @discardableResult
  func retryFailedAIAnswer(_ messageID: UUID) async -> String? {
    guard !isAIChatResponding else { return "回答中です。終わってから、もう一度お試しください。" }
    guard var index = aiMessages.firstIndex(where: { $0.id == messageID }),
          aiMessages[index].role == .assistant, aiMessages[index].failure != nil,
          index > 0, aiMessages[index - 1].role == .user,
          !aiMessages[index].didChangeData, !aiMessages[index].hasUnconfirmedDataChange else {
      return "この回答はもう一度送れません。内容を確認して、入力欄から送り直してください。"
    }
    let user = aiMessages[index - 1]
    let failureMessage = aiMessages[index]
    let conversationID = aiConversationID
    let configuredPersonID = user.personScopeID
      ?? user.pluginIDs.first(where: { $0.hasPrefix("person:") })
        .flatMap { UUID(uuidString: String($0.dropFirst(7))) }
    if let configuredPersonID {
      guard user.attachment == nil,
            user.pluginIDs.allSatisfy({ $0 == "person:" + configuredPersonID.uuidString }) else {
        return "人物の会話では、添付やプラグインを使えません。新しいチャットで送り直してください。"
      }
      guard aiPersonScopeID == configuredPersonID, person(id: configuredPersonID) != nil else {
        return "この人物は削除されたか、会話の対象が変わりました。新しいチャットを開いてください。"
      }
    }
    var preparedAttachment: PreparedAIAttachment?
    if let attachment = user.attachment {
      guard attachment.files.allSatisfy({ FileManager.default.fileExists(atPath: $0.url.path) }) else {
        return "添付ファイルが見つからないため、もう一度送れません。入力欄から添付を選び直してください。"
      }
      let configuration = askAIConfiguration
      if AIEngineService.effectiveEngine(configuration.engine) == .cloud,
         configuration.llm.supportsToolCalling, !configuration.llm.isMemoraIntelligence {
        let capabilities = ModelCapabilities.resolve(llm: configuration.llm)
        let prepared = await AIAttachmentText.prepare(attachment, question: user.text,
          maximumCharacters: AgentAttachmentContext.characterBudget(capabilities: capabilities,
            task: DeepContextPolicy.task(for: user.text)),
          vocabulary: transcriptionVocabulary)
        guard contextAvailableForRetry(),
              AgentAttachmentContext.content(attachment: attachment, prepared: prepared,
                maximumCharacters: AgentAttachmentContext.characterBudget(capabilities: capabilities,
                  task: DeepContextPolicy.task(for: user.text))) != nil else {
          return prepared.failure ?? "添付の本文を読み取れないため、もう一度送れません。入力欄から添付を選び直してください。"
        }
        preparedAttachment = prepared
        // Reading the attachment takes time. The person may have opened another
        // conversation, or sent something else, so the place is found again.
        guard !isAIChatResponding, aiConversationID == conversationID,
              let current = aiMessages.firstIndex(where: { $0.id == messageID }), current > 0,
              aiMessages[current - 1].id == user.id else {
          return "会話が変わったため、送りませんでした。もう一度お試しください。"
        }
        index = current
      }
    }
    // Recover the failed attachment draft without leaving the same question
    // both in the composer and in the transcript.
    clearMatchingComposerQuestion(for: user)
    aiMessages.remove(at: index)
    aiMessages.remove(at: index - 1)
    let sent: Bool
    if let personID = configuredPersonID {
      sent = sendPersonChat(user.text, personID: personID)
    } else {
      sent = sendAIChat(user.text, attachment: user.attachment,
        webSearchRequested: user.webSearchRequested,
        pluginIDs: user.pluginIDs, preparedAttachment: preparedAttachment)
    }
    if sent {
      if composerAttachment == user.attachment { composerAttachment = nil }
      return nil
    }
    if index - 1 <= aiMessages.count {
      aiMessages.insert(contentsOf: [user, failureMessage], at: min(index - 1, aiMessages.count))
    }
    return aiRequestRefusalMessage ?? "送信できませんでした。現在の設定と保存先を確認してください。"
  }

  func contextAvailableForRetry() -> Bool {
    !isRestoring && !isStoreProtected && currentTeamID == nil
  }

  func clearMatchingComposerQuestion(for user: AIChatMessage) {
    let draft = composerDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    let question = user.text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !draft.isEmpty, draft == question else { return }
    composerDraft = ""
    composerMentions = []
  }

  /// Marks a reply as failed without leaving any answer-like body behind.
  func failAIAnswer(_ index: Int, failure: AIAnswerFailure, details: AIAnswerDetails? = nil) {
    guard aiMessages.indices.contains(index) else { return }
    aiMessages[index].failure = failure
    aiMessages[index].text = ""
    aiMessages[index].details = details
    aiMessages[index].isThinking = false
    aiMessages[index].finishedAt = .now
    aiMessages[index].sources = []
    aiMessages[index].searchFinished = false
    aiMessages[index].cloudProvenance = nil
  }

  /// Asks the chat a question. Returns false while an answer is already on its
  /// way, so the caller keeps the text instead of losing it to a refused send.
  @discardableResult
  func sendAIChat(_ question: String, attachment: AIAttachment? = nil, webSearchRequested: Bool = false, pluginIDs: [String] = [], preparedAttachment: PreparedAIAttachment? = nil, backgroundContext: String = "") -> Bool {
    aiRequestRefusalMessage = nil
    guard currentTeamID == nil else {
      aiRequestRefusalMessage = "チームの記録サービスは未接続です。個人の記録をチームの会話へ渡しません。個人ワークスペースで質問してください。"
      return false
    }
    let trimmed = question.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty || attachment != nil, !isAIChatResponding else { return false }
    showChatSide()

    if let personID = aiPersonScopeID {
      guard attachment == nil, pluginIDs.isEmpty else {
        aiRequestRefusalMessage = "人物の会話では、その人の記録だけを使います。新しいチャットで添付やプラグインを指定してください。"
        return false
      }
      return sendPersonChat(trimmed, personID: personID, backgroundContext: backgroundContext)
    }

    if !pluginIDs.isEmpty {
      let selected = AIPluginExecutionPolicy.selectionIDs(pluginIDs, webSearchRequested: webSearchRequested)
      return sendPluginChat(trimmed, pluginIDs: selected, attachment: attachment,
        preparedAttachment: preparedAttachment, webSearchRequested: webSearchRequested)
    }

    if attachment == nil {
      switch AIWebSearchIntent.route(trimmed, requested: webSearchRequested, previousQuery: latestChatWebQuery,
                                     hasBackgroundContext: !backgroundContext.isEmpty) {
      case .search(let query):
        return sendWebSearchChat(trimmed, query: query, webSearchRequested: webSearchRequested)
      case .needsTopic:
        return sendWebSearchChat(trimmed, query: nil, webSearchRequested: webSearchRequested)
      case .none: break
      }
    }

    if let attachment, AIEngineService.effectiveEngine(askAIConfiguration.engine) == .cloud,
       askAIConfiguration.llm.supportsToolCalling, !askAIConfiguration.llm.isMemoraIntelligence {
      let attachmentCapabilities = ModelCapabilities.resolve(llm: askAIConfiguration.llm)
      guard let preparedAttachment, AgentAttachmentContext.content(attachment: attachment, prepared: preparedAttachment,
        maximumCharacters: AgentAttachmentContext.characterBudget(capabilities: attachmentCapabilities,
          task: DeepContextPolicy.task(for: trimmed))) != nil else {
        aiRequestRefusalMessage = preparedAttachment?.failure ?? "添付を解析してから送信してください。入力と添付は残っています。"
        return false
      }
    } else if attachment != nil, AgentAttachmentContext.requestsOperation(trimmed) {
      aiRequestRefusalMessage = "添付からの操作にはツール対応のクラウドAI（自分のキー）が必要です。設定の「使うAI」で選んでください。入力と添付は残っています。"
      return false
    }

    // Asked plainly to remember something: it is kept before answering, and
    // the conversation says so, so it is never kept silently.
    let remembered = isAIMemoryEnabled ? Self.explicitMemory(in: trimmed) : nil
    let didRemember = remembered.map { addAIMemory($0, origin: .told, sourceReference: "conversation:\(aiConversationID)") } ?? false

    if attachment != nil, askAIConfiguration.llm.isMemoraIntelligence {
      return sendGroundedAnswer(trimmed, attachment: attachment, remembered: didRemember ? remembered : nil,
        backgroundContext: backgroundContext, webSearchRequested: webSearchRequested)
    }

    if AIEngineService.effectiveEngine(askAIConfiguration.engine) == .cloud, !askAIConfiguration.llm.supportsToolCalling {
      if !didRemember, Self.shouldRunAsAgent(trimmed, engine: .foundation, hasAttachment: attachment != nil) {
        aiMessages.append(AIChatMessage(role: .user, text: trimmed))
        aiMessages.append(AIChatMessage(role: .assistant, text: "このモデルのツール呼び出しはオフです。対応モデルを設定の「使うAI」で登録して有効にすると、連携サービスや書き込み操作を使えます。通常の質問には回答できます。"))
        return true
      }
      return sendGroundedAnswer(trimmed, attachment: attachment, remembered: didRemember ? remembered : nil,
        backgroundContext: backgroundContext, webSearchRequested: webSearchRequested)
    }

    // One assistant, no mode to choose. A cloud model runs as the agent and
    // decides for itself whether to answer or to do the work. The on-device
    // model is unreliable with tools, so it gets the agent only for a request
    // to do something; a question goes through the grounded answer, which
    // finds the records first and answers from them.
    if Self.shouldRunAsAgent(trimmed, engine: askAIConfiguration.engine, hasAttachment: attachment != nil) {
      let sent = sendAgentChat(question, attachment: attachment, preparedAttachment: preparedAttachment,
        backgroundContext: backgroundContext, webSearchRequested: webSearchRequested)
      if sent, didRemember, let remembered {
        insertMemoryNote(remembered)
      }
      return sent
    }
    return sendGroundedAnswer(trimmed, attachment: attachment, remembered: didRemember ? remembered : nil,
      backgroundContext: backgroundContext, webSearchRequested: webSearchRequested)
  }

  /// Whether a request goes to the agent: always on a cloud model; on the
  /// device only when it asks for something to be done.
  static func shouldRunAsAgent(_ request: String, engine: AIEngine, hasAttachment: Bool) -> Bool {
    // On-device attachments retain the grounded path's small context budget.
    if hasAttachment { return AIEngineService.effectiveEngine(engine) == .cloud }
    if AIEngineService.effectiveEngine(engine) == .cloud { return true }
    let actions = [
      "下書き", "作って", "作成", "追加", "登録", "入れて", "保存", "送って", "送信", "メール",
      "予定", "カレンダー", "タスクに", "資料", "スライド", "覚えて", "移動", "Notion",
      "集計", "何件", "何時間", "振り返り", "振り返って", "Web検索", "ウェブ検索", "Deep Research", "deep research", "ディープリサーチ"
    ]
    return actions.contains { request.contains($0) }
  }

  /// A question answered from the records found for it, in one pass.
  func sendGroundedAnswer(_ trimmed: String, attachment: AIAttachment?, remembered: String?,
                                  backgroundContext: String = "", webSearchRequested: Bool = false) -> Bool {
    let didRemember = remembered != nil
    let configuration = askAIConfiguration
    let engine = configuration.engine
    let llm = configuration.llm
    let scope = AIChatScope.all
    let history = aiConversationContext()
    let previousRequestID = aiChatRequestID
    let requestID = UUID()
    aiChatRequestID = requestID
    BridgeCancellationRegistry.shared.clear(operationID: requestID.uuidString)

    var userMessage = AIChatMessage(role: .user, text: trimmed, attachment: attachment)
    userMessage.webSearchRequested = webSearchRequested
    userMessage.personScopeID = aiPersonScopeID
    aiMessages.append(userMessage)
    if didRemember, let remembered {
      aiMessages.append(Self.memoryNote(remembered))
    }
    let personal = personalContext(
      for: trimmed,
      budget: max(1_000, AIEngineService.contextCharacterLimit(for: engine, llm: llm, task: .chat) / 6)
    )
    // The trace shows the record search that really runs, and its results.
    var placeholder = AIChatMessage(role: .assistant, text: "", isThinking: true)
    // The question as asked, on one line; the internal search words are
    // fragments that would read as noise.
    let oneLine = trimmed.replacingOccurrences(of: "\n", with: " ")
    placeholder.traceQuery = oneLine.isEmpty ? nil : String(oneLine.prefix(60))
    aiMessages.append(placeholder)
    isAIChatResponding = true

    BridgeCancellationRegistry.shared.mark(operationID: previousRequestID?.uuidString, reason: .superseded)
    aiChatTask?.cancel()
    #if DEBUG
    if AIStreamDebugFixture.isSlow {
      let chunks = AIStreamDebugFixture.chunks
      aiChatTask = Task { [weak self] in
        guard let self else { return }
        var written = ""
        for (index, chunk) in chunks.enumerated() {
          if Task.isCancelled { return }
          try? await Task.sleep(for: .milliseconds(160))
          guard !Task.isCancelled, self.aiChatRequestID == requestID else { return }
          written += chunk
          self.updateAgentMessage(placeholder.id) { $0.text = written }
          if index == 13 {
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, self.aiChatRequestID == requestID else { return }
          }
        }
        guard self.aiChatRequestID == requestID else { return }
        self.updateAgentMessage(placeholder.id) {
          $0.text = written
          $0.isThinking = false
          $0.finishedAt = .now
        }
        self.isAIChatResponding = false
        self.aiChatTask = nil
        self.aiChatRequestID = nil
      }
      return true
    }
    #endif
    aiChatTask = Task { [weak self] in
      guard let self else { return }
      guard !Task.isCancelled, self.aiChatRequestID == requestID else { return }
      let allowedMeetings = Self.meetings(in: scope, from: self.meetings)
      let outcome = await self.answer(
        request: AIQuestionRequest(question: trimmed, scope: .global, attachment: attachment, usesConversationSources: true,
          backgroundContext: backgroundContext.isEmpty ? nil : backgroundContext),
        scopeLabel: scope.scopeLabel,
        allowedMeetings: allowedMeetings,
        tasks: Self.openTasks(in: scope, from: self.tasks, meetings: allowedMeetings),
        history: history,
        personal: personal,
        operationID: requestID.uuidString,
        engine: engine,
        llm: llm,
        onContextReady: { [weak self] sources in
          guard let self, !Task.isCancelled, self.aiChatRequestID == requestID else { return }
          self.updateAgentMessage(placeholder.id) { message in
            message.sources = sources
            message.searchFinished = true
          }
          self.recordArtifactReads(sources.map { .meeting($0.meetingID) }, messageID: placeholder.id)
        },
        onAttachmentReady: { [weak self] attachment in
          guard let self, self.aiChatRequestID == requestID,
                let index = self.aiMessages.firstIndex(where: { $0.id == userMessage.id }) else { return }
          self.aiMessages[index].attachment = attachment
        },
        onText: { [weak self] text in
          guard let self, !Task.isCancelled, self.aiChatRequestID == requestID else { return }
          self.updateAgentMessage(placeholder.id) { $0.text = text }
        }
      )

      // A newer chat or question owns the screen now; this result is stale, and
      // only the owner clears the responding state.
      guard self.aiChatRequestID == requestID else { return }
      defer {
        self.isAIChatResponding = false
        self.aiChatTask = nil
        self.aiChatRequestID = nil
      }
      guard !Task.isCancelled else { return }

      // Tell the person what was left out before answering, so a send that
      // carried nothing never looks successful.
      if let unsupported = outcome.unsupportedAttachmentNote,
         let index = self.aiMessages.firstIndex(where: { $0.id == placeholder.id }) {
        self.aiMessages.insert(AIChatMessage(role: .assistant, text: unsupported), at: index)
      }
      // Say when the context had to be trimmed, so a short answer is not taken
      // for a complete one.
      if let note = outcome.contextNote,
         let index = self.aiMessages.firstIndex(where: { $0.id == placeholder.id }) {
        self.aiMessages.insert(AIChatMessage(role: .assistant, text: note), at: index)
      }

      switch outcome.result {
      case .answer(let text):
        if let index = self.aiMessages.firstIndex(where: { $0.id == placeholder.id }) {
          self.aiMessages[index].text = text
          self.aiMessages[index].details = outcome.details
          self.aiMessages[index].isThinking = false
          self.aiMessages[index].finishedAt = .now
          // Only records that were actually sent are offered as grounds.
          self.aiMessages[index].sources = outcome.sources
          self.aiMessages[index].sourceCitations = outcome.sourceCitations
          self.aiMessages[index].attachmentCitations = outcome.attachmentCitations
          self.settleTraceSteps(at: index, as: .done)
        }
        self.saveAIExchange(
          question: outcome.question,
          answer: text,
          scopeLabel: outcome.scopeLabel,
          engineLabel: outcome.details.engineLabel,
          modelLabel: outcome.details.modelLabel
        )

      case .failure(let failure):
        // Cancellation is not a failure to report; the newer request answers.
        guard failure != .cancelled else { return }
        self.recoverFailedAttachmentRequest(userMessage.id)
        if let index = self.aiMessages.firstIndex(where: { $0.id == placeholder.id }) {
          self.settleTraceSteps(at: index, as: .failed)
          self.failAIAnswer(index, failure: failure, details: outcome.details)
        }
      }
    }

    return true
  }


}

/// A bundle of transcript lines kept together when a record is too large to send
/// whole, with where it starts and how well it matches the question.
struct ScoredSpan {
  static let maxLength = 800
  var start: TimeInterval
  var text: String
  var score: Int
}
