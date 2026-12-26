import SwiftUI
import Combine
import UIKit

struct SearchView: View {
  @Environment(MemoraModel.self) private var model
  @State private var isSearchSheetPresented = false
  @State private var screenshotShare: AIAnswerShareContent?
  @Binding var isHistoryPresented: Bool
  var isComposing = false
  var onOpenSidebar: () -> Void
  var intelligenceMotion: IntelligenceMotionController
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    @Bindable var model = model

    return NavigationStack {
      // One assistant, one conversation: Memora's mark at the top, the
      // messages below it.
      Group {
        if model.aiMessages.isEmpty {
          chatEmptyState
        } else {
          chatTranscript
        }
      }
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
        VStack(spacing: MemoraSpacing.md) {
          assistantHeader
          if model.isRecording {
            ActiveRecordingStrip()
              .padding(.horizontal, MemoraSpacing.lg)
          }
        }
        .padding(.bottom, MemoraSpacing.sm)
        // Keep the header transparent so the motion field finishes behind it
        // without an opaque white band floating over the gradient.
      }
      // Tapping the conversation puts the keyboard away.
      .contentShape(Rectangle())
      .simultaneousGesture(TapGesture().onEnded { dismissKeyboard() })
      .toolbar(.hidden, for: .navigationBar)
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
            model.continueAIConversation(from: entry)
          },
          delete: { model.deleteAIHistoryEntry($0) }
        )
      }
      // iOS tells the app after a screenshot is taken; the answer on screen
      // can then be offered as a card instead of the raw capture.
      .onReceive(NotificationCenter.default.publisher(for: UIApplication.userDidTakeScreenshotNotification)) { _ in
        presentScreenshotShare()
      }
      .sheet(item: $screenshotShare) { content in
        AIAnswerShareSheet(content: content)
      }
    }
  }

  /// Stop the background GPU loop while Ask AI is covered or replaced by
  /// another surface, not only when the tab itself is switched.
  private var isIntelligenceMotionVisible: Bool {
    model.selectedTab == .askAI && !model.hasBlockingRootPresentation
      && !isSearchSheetPresented && !isHistoryPresented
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

  private var chatTranscript: some View {
    ScrollViewReader { proxy in
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.section) {
          if let first = model.aiMessages.first {
            Text(MemoraFormat.dateTime(first.createdAt))
              .font(MemoraTypography.metadata)
              .foregroundStyle(MemoraPalette.textSecondary)
              .frame(maxWidth: .infinity)
          }
          ForEach(model.aiMessages) { message in
            AIMessageView(message: message, animates: message.id == model.aiMessages.last?.id)
              .id(message.id)
          }
          Color.clear.frame(height: 1).id(ConversationScrollFollowing.bottomID)
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.xxl)
        .frame(maxWidth: .infinity)
      }
      .scrollDismissesKeyboard(.interactively)
      .contentMargins(.bottom, model.bottomContentClearance, for: .scrollContent)
      .tracksRootTabScroll()
      // The pull that starts a new chat needs the rubber band even when the
      // conversation is shorter than the screen.
      .scrollBounceBehavior(.always)
      .modifier(ConversationScrollFollowing(proxy: proxy, latestMessageID: model.aiMessages.last?.id,
        isBusy: model.isAIChatResponding, bottomInset: model.bottomContentClearance))
      .modifier(ConversationPullToNewChat {
        model.startNewAIChat()
      })
      // An approval card needs to be seen to be answered, so the keyboard
      // steps aside and the card scrolls into view.
      .onChange(of: model.pendingAgentApproval?.id) { _, id in
        guard id != nil else { return }
        dismissKeyboard()
        scrollToLatest(proxy)
      }
    }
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
      onNewChat: { model.startNewAIChat() },
      onHistory: { isHistoryPresented = true },
      onSearch: { isSearchSheetPresented = true }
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
}
