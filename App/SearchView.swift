import SwiftUI
import Combine
import UIKit

struct SearchView: View {
  @Environment(MemoraModel.self) private var model
  @State private var transcriptHeight: CGFloat = 0
  @State private var sentQuestion = false
  @State private var isSearchSheetPresented = false
  @State private var screenshotShare: AIAnswerShareContent?
  @Binding var isHistoryPresented: Bool
  var isComposing = false
  var onOpenSidebar: () -> Void
  var intelligenceMotion: IntelligenceMotionController
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.memoraAuroraActive) private var auroraActive
  @AppStorage("memora.askAI.workMode") private var isWorkMode = false
  @State private var handoff = AskAIHandoffCard.Store.shared
  @State private var historyEntry: AIConversationEntry?
  @State private var isWorkFinishedPresented = false
  @State private var workDestination: AskAIWorkView.Destination?
  @State private var activeReport: ResearchPlan.ReportOpen?
  @State private var refusal: String?
  @State private var conversationReselectToken: UUID?

  var body: some View {
    @Bindable var model = model

    return NavigationStack {
      ZStack(alignment: .top) {
        if isWorkMode {
          AskAIWorkView(onOpenReport: { activeReport = $0 })
            .transition(branchTransition(isWork: true))
        } else {
          chatContent
            .transition(branchTransition(isWork: false))
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      .memoraTabContent(isSelected: model.selectedTab == .askAI)
      .background {
        if FeatureFlags.isIntelligenceMotionEnabled {
          IntelligenceMotionBackdrop(
            controller: intelligenceMotion,
            activity: model.askAIIntelligenceActivity,
            isVisible: isIntelligenceMotionVisible
          )
        } else {
          MemoraPalette.background
        }
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        VStack(spacing: MemoraSpacing.sm) {
          assistantHeader
            .memoraEnter()
          if model.isRecording {
            ActiveRecordingStrip()
              .padding(.horizontal, MemoraSpacing.lg)
          }
          MemoraSectionPicker(items: [false, true], selection: $isWorkMode,
            title: { $0 ? "ワーク" : "チャット" }, compact: true, showsTrack: true,
            horizontalPadding: MemoraSpacing.screen,
            counts: [true: activeResearchCount])
            .memoraEnter()
        }
        // The motion field now rises from the bottom and has melted into the
        // page long before it reaches here, so the header can cover the text
        // that scrolls under it without cutting the colour.
        .background { MemoraHeaderCover() }
      }
      .contentShape(Rectangle())
      .simultaneousGesture(TapGesture().onEnded {
        if !isWorkMode { dismissKeyboard() }
      })
      .toolbar(.hidden, for: .navigationBar)
      .navigationDestination(item: $historyEntry) { entry in
        AIHistoryDetailView(
          entry: entry,
          ask: { question in
            historyEntry = nil
            model.sendAIChat(question)
          },
          openProjectAction: { id in
            historyEntry = nil
            model.openProject(id)
          }
        )
      }
      .onChange(of: historyEntry?.id) { _, _ in
        AskAIHandoffCard.Store.shared.viewedHistoryEntry = historyEntry
      }
      .onChange(of: model.aiConversationID) { _, _ in
        if historyEntry != nil { historyEntry = nil }
        AskAIHandoffCard.Store.shared.viewedHistoryEntry = nil
      }
      .onChange(of: model.tabReselectRequest) { _, request in
        guard request?.tab == .askAI else { return }
        let wasAtConversationRoot = !isSearchSheetPresented && !isHistoryPresented
          && !isWorkFinishedPresented && historyEntry == nil
        isSearchSheetPresented = false
        isHistoryPresented = false
        isWorkFinishedPresented = false
        if historyEntry != nil { historyEntry = nil }
        if wasAtConversationRoot { conversationReselectToken = request?.id }
      }
      .onChange(of: model.aiMessages.last?.id) { _, _ in
        if model.isAIChatResponding || model.aiMessages.last?.role == .user {
          isWorkMode = false
        }
      }
      .onChange(of: model.sidebarSearchRequest) { _, request in
        guard request != nil, model.selectedTab == .askAI, !model.isToolsPresented else { return }
        isSearchSheetPresented = true
      }
      .sheet(isPresented: $isSearchSheetPresented) {
        searchSheet
      }
      .sheet(isPresented: $isHistoryPresented) {
        AIHistoryView(
          entries: model.aiHistory,
          ask: { question in
            isHistoryPresented = false
            Task {
              try? await Task.sleep(for: .milliseconds(250))
              model.sendAIChat(question)
            }
          },
          continueConversation: { entry in
            isHistoryPresented = false
            isWorkMode = false
            historyEntry = entry
          },
          delete: { model.deleteAIHistoryEntry($0) }
        )
      }
      .sheet(item: Binding(get: { handoff.workPlan }, set: { handoff.workPlan = $0 }),
             onDismiss: openReportAfterPlan) {
        ResearchPlanSheet(plan: $0)
      }
      .sheet(item: $workDestination) { destination in
        NavigationStack {
          Group {
            switch destination {
            case .jobs: JobsStatusView()
            case .mailDrafts: MailDraftsView(isSheetRoot: true)
            case .webResearch: WebResearchSettingsView(isSheetRoot: true)
            }
          }
          .toolbar {
            ToolbarActionItem(usesSystemBackground: false, placement: .cancellationAction) {
              ToolbarIconButton("閉じる", icon: .xmark) { workDestination = nil }
            }
          }
        }
      }
      .sheet(isPresented: $isWorkFinishedPresented) {
        AskAIWorkView.FinishedSheet { id in
          isWorkFinishedPresented = false
          activeReport = ResearchPlan.ReportOpen(reportID: id, opensProgress: false)
        }
      }
      .fullScreenCover(item: $activeReport) { open in
        if open.opensProgress {
          ResearchProgressView(reportID: open.reportID)
        } else {
          NavigationStack {
            WebResearchDetailView(reportID: open.reportID)
          }
        }
      }
      .alert("送信できませんでした", isPresented: Binding(get: { refusal != nil }, set: { if !$0 { refusal = nil } })) {
        Button("閉じる", role: .cancel) { refusal = nil }
      } message: {
        Text(refusal ?? "")
      }
      .onChange(of: handoff.reportToOpen?.reportID, initial: true) { _, id in
        guard id != nil else { return }
        openReportAfterPlan()
      }
      .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
        presentScreenshotShare()
      }
      .sheet(item: $screenshotShare) { content in
        AIAnswerShareSheet(content: content)
      }
      .memoraScreenEntrance()
    }
  }

  /// Stop the background GPU loop while Ask AI is covered or replaced by
  /// another surface, not only when the tab itself is switched.
  private var isIntelligenceMotionVisible: Bool {
    model.selectedTab == .askAI && !model.hasBlockingRootPresentation
      && !isSearchSheetPresented && !isHistoryPresented && historyEntry == nil
  }

  private func presentScreenshotShare() {
    guard model.selectedTab == .askAI,
          !model.isToolsPresented,
          !isSearchSheetPresented,
          !isHistoryPresented,
          screenshotShare == nil,
          let answer = model.aiMessages.last(where: {
            $0.role == .assistant && !$0.isThinking && !$0.text.isEmpty
          })
    else { return }
    screenshotShare = model.answerShareContent(for: answer)
  }

  private var chatContent: some View {
    Group {
      if model.aiMessages.isEmpty && handoff.pending == nil {
        chatEmptyState
      } else {
        chatTranscript
      }
    }
  }

  /// The question sent from this screen. Opening an older conversation leaves
  /// it nil, so nothing is moved or padded there.
  private var newestQuestionID: UUID? {
    guard sentQuestion else { return nil }
    return model.aiMessages.last { $0.role == .user }?.id
  }

  private var newestReplyID: UUID? {
    guard newestQuestionID != nil, let last = model.aiMessages.last, last.role == .assistant else { return nil }
    return last.id
  }

  private var chatTranscript: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.section) {
          if let first = model.aiMessages.first {
            Text(MemoraFormat.dateTime(first.createdAt))
              .font(MemoraTypography.metadata)
              .foregroundStyle(memoraAuroraSecondary(auroraActive))
              .frame(maxWidth: .infinity)
          }
          ForEach(model.aiMessages) { message in
            AIMessageView(
              message: message,
              animates: message.id == model.aiMessages.last?.id,
              isNewlySent: message.role == .user
                && message.id == model.aiMessages.last(where: { $0.role == .user })?.id
                && model.isAIChatResponding
            )
            .conversationReplySpace(message.id == newestReplyID, visibleHeight: transcriptHeight)
            .id(message.id)
          }
          if let pending = handoff.pending {
            handoffExchange(pending)
              .id(pending.id)
          }
          Color.clear.frame(height: 1).id(ConversationScrollFollowing.bottomID)
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.top, MemoraSpacing.xl)
        .padding(.bottom, MemoraSpacing.xxl)
        .frame(maxWidth: .infinity)
      }
      .scrollDismissesKeyboard(.interactively)
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .tracksRootTabScroll()
      .scrollBounceBehavior(.always)
      .modifier(ConversationScrollFollowing(proxy: proxy, questionID: newestQuestionID,
        isBusy: model.isAIChatResponding, bottomInset: model.bottomContentClearance, visibleHeight: $transcriptHeight))
      .onChange(of: model.isAIChatResponding, initial: true) { _, responding in
        if responding { sentQuestion = true }
      }
      .onChange(of: model.aiMessages.first?.id) { _, _ in
        sentQuestion = model.isAIChatResponding
      }
      .modifier(ConversationPullToNewChat {
        handoff.pending = nil
        model.startNewAIChat()
      })
      .onChange(of: handoff.pending?.id) { _, id in
        guard id != nil else { return }
        scrollToLatest(proxy)
      }
      // An approval card needs to be seen to be answered, so the keyboard
      // steps aside and the card scrolls into view.
      .onChange(of: model.pendingAgentApproval?.id) { _, id in
        guard id != nil else { return }
        dismissKeyboard()
        scrollToLatest(proxy)
      }
      .onChange(of: conversationReselectToken) { _, token in
        guard token != nil, !isWorkMode else { return }
        if let topID = model.aiMessages.first?.id ?? handoff.pending?.id {
          withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) {
            proxy.scrollTo(topID, anchor: .top)
          }
        }
      }
    }
  }

  @ViewBuilder
  private func handoffExchange(_ pending: AskAIHandoffCard.Pending) -> some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
      AIUserMessageView(text: pending.question, attachmentName: nil, isNew: true)
      VStack(alignment: .leading, spacing: MemoraSpacing.lg) {
        Text("調べる所が多いので、ワークで進めるのがよさそうです。")
          .font(MemoraTypography.readingBody)
          .foregroundStyle(MemoraPalette.textPrimary)
          .lineSpacing(MemoraTypography.readingLineSpacing)
          .fixedSize(horizontal: false, vertical: true)
        AskAIHandoffCard(plan: pending.plan, onAnswerHere: {
          answerHandoffHere(pending)
        }, onMoveToWork: {
          moveHandoffToWork(pending)
        })
      }
    }
  }

  private func answerHandoffHere(_ pending: AskAIHandoffCard.Pending) {
    handoff.pending = nil
    if !model.sendAIChat(pending.question) {
      refusal = model.aiRequestRefusalMessage ?? "送信できませんでした。もう一度お試しください。"
    }
  }

  private var activeResearchCount: Int {
    model.webResearchReports.filter {
      $0.workspaceID == model.currentTeamID && $0.mode == .deepResearch && $0.isChatSearch != true
        && ($0.status == .searching || $0.status == .writing || model.webResearchBusyIDs.contains($0.id))
    }.count
  }

  private func moveHandoffToWork(_ pending: AskAIHandoffCard.Pending) {
    handoff.pending = nil
    handoff.workPlan = pending.plan
    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.25)) { isWorkMode = true }
  }

  private func openReportAfterPlan() {
    guard let open = handoff.reportToOpen else { return }
    handoff.reportToOpen = nil
    activeReport = open
  }

  private func dismissKeyboard() {
    model.composerDismissRequests += 1
  }

  private func scrollToLatest(_ proxy: ScrollViewProxy) {
    withAnimation(reduceMotion ? nil : .smooth(duration: 0.3)) {
      proxy.scrollTo(ConversationScrollFollowing.bottomID, anchor: .bottom)
    }
  }

  private var chatEmptyState: some View {
    AgentPromptSuggestionsView(isComposing: isComposing)
  }

  private var assistantHeader: some View {
    AskAIHeader(
      onOpenSidebar: onOpenSidebar,
      onNewChat: {
        handoff.pending = nil
        historyEntry = nil
        model.startNewAIChat()
      },
      onHistory: {
        if isWorkMode { isWorkFinishedPresented = true } else { isHistoryPresented = true }
      },
      onSearch: { isSearchSheetPresented = true },
      isWorkMode: isWorkMode,
      onWorkFinished: { isWorkFinishedPresented = true },
      workMenuActions: [
        .init(title: "処理の状況", icon: .listOrdered) { workDestination = .jobs },
        .init(title: "メール下書き", icon: .envelope) { workDestination = .mailDrafts },
        .init(title: "Web検索・調査", icon: .gCircle) { workDestination = .webResearch }
      ]
    )
  }

  private var searchSheet: some View {
    RecordSearchSheet { question in
      Task {
        try? await Task.sleep(for: .milliseconds(250))
        model.sendAIChat(question)
      }
    }
  }

  /// Chat and work move with the thumb: right when work is chosen, left when
  /// chat is chosen. Leaving content clears faster than the arriving content.
  private func branchTransition(isWork: Bool) -> AnyTransition {
    guard !reduceMotion else {
      return .opacity.animation(reduceMotion ? nil : .linear(duration: 0.12))
    }
    let incoming: CGFloat = isWork ? -44 : 44
    let outgoing: CGFloat = isWork ? -40 : 40
    let reduceMotionArrive = reduceMotion ? nil : Animation.timingCurve(0.16, 0.84, 0.3, 1, duration: 0.35)
    let reduceMotionLeave = reduceMotion ? nil : Animation.easeOut(duration: 0.20)
    return .asymmetric(
      insertion: .offset(x: incoming).combined(with: .opacity).animation(reduceMotionArrive),
      removal: .offset(x: outgoing).combined(with: .opacity).animation(reduceMotionLeave)
    )
  }
}
