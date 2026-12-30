import SwiftUI
import UIKit

/// One chat bubble: the person on the right, the assistant on the left with the
/// reasoning tucked behind a disclosure.
struct AIMessageView: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @Environment(\.openURL) private var openURL
  @Environment(\.dynamicTypeSize) private var typeSize
  var message: AIChatMessage
  /// Only the latest reply streams; older ones are already settled.
  var animates = true
  /// The just-sent question rises from the composer once.
  var isNewlySent = false
  /// The records were shown being read while this answer was written here.
  @State private var readsHere = false
  @State private var openDocument: MemoraDocument?
  @State private var editingTask: MemoraTask?
  /// A cited record opened from an inline citation.
  @State private var citedSource: ArtifactSourceTarget?
  @State private var isSourcesOpen = false
  @State private var savingWebReportID: UUID?
  @State private var attachmentFile: AIAttachment.File?
  @State private var reactingWebSourceID: UUID?
  @State private var reactionTask: Task<Void, Never>?

  var body: some View {
    switch message.role {
    case .user:
      userBubble
    case .assistant:
      assistantReply
    }
  }

  private var userBubble: some View {
    VStack(alignment: .trailing, spacing: MemoraSpacing.xs) {
      AIUserMessageView(text: message.text, attachmentName: message.attachment?.displayName,
        restoreInput: {
          model.restoreAIRequestToComposer(message)
        }, isNew: isNewlySent)
      if let attachment = message.attachment {
        Menu("添付資料を開く", icon: .paperclip) {
          ForEach(attachment.files) { file in
            Button(file.name) { attachmentFile = file }
          }
        }.font(MemoraTypography.metadata).frame(minHeight: MemoraSpacing.touchTarget)
      }
    }
    .sheet(item: $attachmentFile) { file in ConversationAttachmentView(file: file) }
  }

  @ViewBuilder
  private var assistantReply: some View {
    if let failure = message.failure {
      AIAnswerFailureCard(failure: failure, message: message)
    } else {
      answerBody
    }
  }

  private var answerBody: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      if message.isThinking || readsHere, !message.sources.isEmpty, message.agentSteps.isEmpty {
        AIReadingSourcesView(sources: message.sources, isAnswering: !message.isThinking || !message.text.isEmpty)
          // Kept after the answer ends, so the text does not jump up.
          .onAppear { if message.isThinking { readsHere = true } }
      } else if isQuietWaiting {
        quietWaiting
      } else if ThinkingTraceView.hasTrace(message) {
        ThinkingTraceView(message: message)
      }

      if let approval = model.pendingAgentApproval, approval.messageID == message.id {
        AgentApprovalCard(approval: approval)
          .transition(.opacity.combined(with: .scale(scale: 0.97)))
      }

      if let questions = model.pendingAgentQuestions, questions.messageID == message.id {
        AgentQuestionCard(request: questions)
          .id(questions.id)
          .transition(.opacity.combined(with: .move(edge: .bottom)))
      }

      if !message.text.isEmpty {
        // Memora's answer reads as plain text on the page, not a balloon.
        answerText
          .tint(memoraAuroraSecondary(auroraActive))
          .frame(maxWidth: .infinity, alignment: .leading)
      }

      if message.wasStopped, message.text != "ここで止めました" {
        Text("ここで止めました")
          .font(MemoraTypography.metadata)
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
          .frame(maxWidth: .infinity, alignment: .leading)
      }

      if !message.isThinking {
        if let report = researchCompletionReport {
          researchCompletionRow(report)
        } else {
          answerSources
        }
      }

      ForEach(message.webResearchReportIDs, id: \.self) { id in
        if researchCompletionReport == nil, let report = model.webResearch(id: id), !report.sources.isEmpty {
          if message.text.isEmpty || sentWebSources(report).isEmpty {
            NavigationLink("出典 \(report.sources.count)件") { WebResearchDetailView(reportID: id) }
              .frame(minHeight: MemoraSpacing.touchTarget)
          }
          if !message.isThinking, report.savedProjectID == nil {
            Button("フォルダにまとめる") { savingWebReportID = id }.frame(minHeight: MemoraSpacing.touchTarget)
          }
        }
      }
      ForEach(message.documentIDs, id: \.self) { id in
        if let document = model.document(id: id) {
          AgentDocumentCard(document: document) { openDocument = document }
        }
      }
      ForEach(message.createdTaskIDs, id: \.self) { id in
        if let task = model.task(id: id) {
          Button { editingTask = model.task(id: id) } label: {
            Label(task.title, icon: .checklist)
              .font(MemoraTypography.secondary).multilineTextAlignment(.leading)
              .frame(maxWidth: .infinity, minHeight: MemoraSpacing.touchTarget, alignment: .leading)
          }.tint(MemoraPalette.textPrimary)
        }
      }

      if !message.isThinking, !message.text.isEmpty, researchCompletionReport == nil {
        AIReplyActionsRow(message: message,
          excerptCount: spokenSources.reduce(0) { $0 + $1.excerpts.count },
          isSourcesOpen: isSourcesOpen,
          toggleSources: { isSourcesOpen.toggle() },
          writesClosingMark: animates)
      }

      if !message.isThinking {
        if !message.sourceCitations.isEmpty || !message.attachmentCitations.isEmpty {
          DisclosureGroup("出典") {
            SourceCitationList(citations: message.sourceCitations)
            AttachmentCitationList(citations: message.attachmentCitations)
          }
          .font(MemoraTypography.metadata)
          .frame(minHeight: MemoraSpacing.touchTarget)
        }
      }

      let followUps = model.followUps(for: message)
      if !followUps.isEmpty {
        AIFollowUpList(prompts: followUps, title: "続けて聞く") {
          model.sendAIChat($0)
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(reduceMotion ? nil : MemoraMotion.control, value: isSourcesOpen)
    .sheet(isPresented: Binding(get: { savingWebReportID != nil }, set: { if !$0 { savingWebReportID = nil } })) {
      if let id = savingWebReportID { WebResearchSaveSheet(reportID: id) }
    }
    .sheet(item: $openDocument) { document in
      NavigationStack {
        DocumentDetailView(documentID: document.id, showsCloseButton: true)
      }
    }
    .sheet(item: $editingTask) { task in TaskEditView(task: task) }
    .sheet(item: $citedSource) { target in
      ArtifactSourceDetailView(target: target, workspaceID: model.artifactProvenance(for: message).workspaceID)
    }
    .sheet(isPresented: Binding(
      get: {
        guard model.pendingAgentApproval?.messageID == message.id else { return false }
        return model.pendingAgentApproval?.taskDrafts != nil
      },
      set: { _ in }
    )) {
      if let approval = model.pendingAgentApproval, approval.taskDrafts != nil {
        AgentTaskDraftEditor(approvalID: approval.id)
      }
    }
    .onDisappear { reactionTask?.cancel() }
  }

  private var isQuietWaiting: Bool {
    message.isThinking && message.agentSteps.isEmpty && message.text.isEmpty
      && model.pendingAgentApproval?.messageID != message.id
      && model.pendingAgentQuestions?.messageID != message.id
  }

  /// Thinking: the pen writes, the reason follows, and the answer's shape waits below.
  private var quietWaiting: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      HStack(spacing: MemoraSpacing.sm) {
        MemoraWritingMark(width: 52)
        Text(ThinkingTraceView.statusLabel(for: message, model: model))
          .font(MemoraTypography.secondary)
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
      }
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(Text(ThinkingTraceView.statusLabel(for: message, model: model)))
      .accessibilityIdentifier("ai.waitingStatus")
      MemoraSkeleton(rowCount: 1)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 96, alignment: .top)
        .accessibilityHidden(true)
    }
  }

  /// The answer, with the records it really cited as inline links. While it is
  /// read aloud the same phrases stay in place and the current one is in full ink.
  @ViewBuilder
  private var answerText: some View {
    if model.isSpeakingAnswer(message.id), !model.answerSpeech.phrases.isEmpty {
      AnswerSpeechHighlightView(phrases: model.answerSpeech.phrases,
                                currentIndex: model.answerSpeech.phraseIndex) { index in
        model.startAnswerSpeech(message, fromPhrase: index)
      }
    } else {
      let report = message.webResearchReportIDs.last.flatMap { model.webResearch(id: $0) }
      let sent = webReportSources(report)
      let markdownTransform: (String) -> String = { markdown in
        let researched = !sent.isEmpty ? WebResearchContext.markdownLinked(markdown, sent: sent) : markdown
        return AnswerCitations.linked(researched, sources: message.sources,
          allowedTargets: model.answerCitationTargets(for: message))
      }

      AIResponseText(text: message.text, isStreaming: message.isThinking, messageID: message.id, animates: animates, markdownTransform: markdownTransform)
        .environment(\.openURL, OpenURLAction { url in
          if url.scheme == WebResearchContext.citationScheme {
            guard let source = WebResearchContext.source(for: url, sent: sent) else { return .discarded }
            reactToWebSource(source)
            return .handled
          }
          if url.scheme == AnswerCitations.scheme || url.scheme?.lowercased() == "memora" {
            guard let target = model.answerCitationTarget(for: url, message: message) else { return .discarded }
            InteractionFeedback.shared.send(.tap)
            citedSource = target
            return .handled
          }
          return .systemAction
        })
    }
  }

  private func reactToWebSource(_ source: WebResearchSource) {
    reactionTask?.cancel()
    InteractionFeedback.shared.send(.tap)
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { reactingWebSourceID = source.id }
    reactionTask = Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(250))
      guard !Task.isCancelled else { return }
      withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.25)) {
        if reactingWebSourceID == source.id { reactingWebSourceID = nil }
      }
    }
  }

  /// A finished planned research left by the assistant in the asking chat.
  private var researchCompletionReport: WebResearchReport? {
    guard message.role == .assistant, message.text == "調べ終わりました",
          let id = message.webResearchReportIDs.last, let report = model.webResearch(id: id),
          report.mode == .deepResearch, report.isChatSearch != true else { return nil }
    return report
  }

  private func researchCompletionRow(_ report: WebResearchReport) -> some View {
    AIAnswerSourceViews.SourceCard {
      NavigationLink {
        WebResearchDetailView(reportID: report.id)
      } label: {
        AIAnswerSourceViews.RecordRow(
          title: report.query.isEmpty ? "調べたこと" : report.query,
          dateText: "Web \(report.sources.count)件 · \(AIAnswerSourceViews.stamp(report.createdAt))",
          icon: .gCircle
        )
      }
      .buttonStyle(MemoraRowButtonStyle())
      .accessibilityLabel("\(report.query)、調べ終わりました、Web \(report.sources.count)件")
      .accessibilityHint("調べたことを開きます")
    }
  }

  private func webReportSources(_ report: WebResearchReport?) -> [WebResearchSource] {
    guard let report else { return [] }
    let sent = report.sources.filter { report.sentSourceIDs?.contains($0.id) == true }
    if !sent.isEmpty { return sent }
    if report.isChatSearch == true { return report.sources }
    return []
  }

  private func sentWebSources(_ report: WebResearchReport) -> [WebResearchSource] {
    webReportSources(report)
  }

  /// Records with lines that can be played back.
  private var spokenSources: [AIChatSource] {
    message.sources.filter { !$0.excerpts.isEmpty }
  }

  private var webSources: [WebResearchSource] {
    let report = message.webResearchReportIDs.last.flatMap { model.webResearch(id: $0) }
    return webReportSources(report)
  }

  /// Two cards side by side, one per line in large text.
  private var recordColumns: [GridItem] {
    Array(repeating: GridItem(.flexible(minimum: 0), spacing: MemoraSpacing.md, alignment: .top),
          count: typeSize.isAccessibilitySize ? 1 : 2)
  }

  /// Web results and the person's own records, kept in separate groups.
  @ViewBuilder
  private var answerSources: some View {
    let web = webSources
    let records = message.sources
    if !web.isEmpty || !records.isEmpty {
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        if !web.isEmpty {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            AIAnswerSourceViews.SectionTitle(title: "Webで見つけたもの")
            AIAnswerSourceViews.SourceCard {
              ForEach(Array(web.enumerated()), id: \.element.id) { index, source in
                let isReacting = reactingWebSourceID == source.id
                Button {
                  InteractionFeedback.shared.send(.tap)
                  openURL(source.url)
                } label: {
                  AIAnswerSourceViews.WebRow(source: source, number: index + 1)
                }
                .buttonStyle(MemoraRowButtonStyle())
                .offset(y: isReacting && !reduceMotion ? -7 : 0)
                .overlay {
                  RoundedRectangle(cornerRadius: MemoraRadius.card, style: .continuous)
                    .strokeBorder(MemoraPalette.textPrimary, lineWidth: 2)
                    .opacity(isReacting ? 1 : 0)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
                .animation(reduceMotion ? nil : MemoraMotion.control, value: isReacting)
                .accessibilityLabel("\(index + 1)、\(source.title)、\(source.url.host ?? "Web")、\(AIAnswerSourceViews.seen(source.retrievedAt))")
                .accessibilityHint("元のページを開きます")
                if index < web.count - 1 { MemoraRowDivider(trailingInset: MemoraSpacing.lg) }
              }
            }
          }
          .memoraEnter()
        }
        if !records.isEmpty {
          VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
            AIAnswerSourceViews.SectionTitle(title: web.isEmpty ? "もとの記録" : "自分の記録")
            LazyVGrid(columns: recordColumns, alignment: .leading, spacing: MemoraSpacing.md) {
              ForEach(Array(records.enumerated()), id: \.offset) { index, source in
                let meeting = model.meeting(id: source.meetingID)
                let folder = meeting?.spaceID.flatMap { model.space(id: $0) }
                let number = web.isEmpty ? nil : web.count + index + 1
                NavigationLink {
                  MeetingDetailView(meetingID: source.meetingID)
                } label: {
                  AIAnswerSourceViews.RecordCard(
                    title: source.title,
                    dateText: meeting.map { AIAnswerSourceViews.stamp($0.createdAt) } ?? "元の記録",
                    number: number,
                    tone: model.tone(forFolder: folder?.id),
                    symbol: folder?.symbol
                  )
                }
                .buttonStyle(MemoraRowButtonStyle())
                .accessibilityLabel((number.map { "\($0)、" } ?? "") + AIAnswerSourceViews.spokenLabel(for: source))
                .accessibilityHint("記録を開きます")
              }
            }
            if isSourcesOpen, !spokenSources.isEmpty {
              AIAnswerSourceViews.SourceCard {
                ForEach(Array(spokenSources.enumerated()), id: \.offset) { sourceIndex, source in
                  if sourceIndex > 0 { MemoraRowDivider(trailingInset: MemoraSpacing.lg) }
                  Text(source.title)
                    .font(MemoraTypography.secondary.weight(.semibold))
                    .foregroundStyle(MemoraPalette.textPrimary)
                    .padding(.horizontal, MemoraSpacing.lg)
                    .padding(.top, MemoraSpacing.md)
                    .accessibilityAddTraits(.isHeader)
                  ForEach(Array(source.excerpts.enumerated()), id: \.offset) { _, excerpt in
                    NavigationLink {
                      MeetingDetailView(meetingID: source.meetingID, initialPlaybackStart: excerpt.start)
                    } label: {
                      AIAnswerSourceViews.ExcerptRow(excerpt: excerpt)
                        .padding(.horizontal, MemoraSpacing.lg)
                        .padding(.vertical, MemoraSpacing.sm)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(MemoraRowButtonStyle())
                    .accessibilityLabel("\(MemoraFormat.duration(excerpt.start))、\(excerpt.text)")
                    .accessibilityHint("この位置から再生します")
                  }
                }
              }
            }
          }
          .memoraEnter()
        }
      }
    }
  }
}
