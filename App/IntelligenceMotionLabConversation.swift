#if DEBUG
import SwiftUI

/// The Lab preview is built from the real Ask AI background, header, message
/// view, status line, typography and composer. Only the conversation content is
/// a local fixture; nothing is sent, saved, or inserted into the real thread.
struct IntelligenceMotionLabConversation: View {
  var controller: IntelligenceMotionController
  var stage: IntelligenceMotionLabStage
  var displayedText: String
  @Binding var draft: String
  @Binding var attachment: AIAttachment?
  var onStop: () -> Void

  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private static let fixtureDate = Date(timeIntervalSince1970: 1_792_353_600)
  private static let userID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000B000")!
  private static let assistantID = UUID(uuidString: "A8E50000-0000-4000-8000-00000000B001")!

  static let question = "来週の打ち合わせに向けて、決まったことを整理して。"
  static let answer = """
  来週の打ち合わせに向けて、記録から確認できた点を整理しました。

  - 公開範囲は社内に限定し、来週水曜までに田中さんが最終確認します。
  - 見積もりはまだ確定していません。金曜の回答を待って更新します。

  残っているのは見積もりの確認と、共有先の最終確認です。
  """

  var body: some View {
    NavigationStack {
      ScrollView {
        LazyVStack(alignment: .leading, spacing: MemoraSpacing.section) {
          Text(Self.fixtureDate.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened)
            .locale(Locale(identifier: "ja_JP"))))
            .font(MemoraTypography.metadata)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
          AIMessageView(message: userMessage, animates: false)
          AIMessageView(message: assistantMessage, animates: stage == .streaming)
        }
        .frame(maxWidth: MemoraSpacing.readingWidth, alignment: .leading)
        .padding(.horizontal, MemoraSpacing.screen)
        .padding(.vertical, MemoraSpacing.xxl)
        .frame(maxWidth: .infinity)
      }
      .scrollDismissesKeyboard(.interactively)
      .background {
        IntelligenceMotionBackdrop(
          controller: controller,
          activity: stage.activity,
          isVisible: true
        )
      }
      .safeAreaInset(edge: .top, spacing: 0) {
        VStack(spacing: MemoraSpacing.md) {
          AskAIHeader(
            onOpenSidebar: {},
            onNewChat: {},
            onHistory: {},
            onSearch: {}
          )
        }
        .padding(.bottom, MemoraSpacing.sm)
        .background {
          MemoraPalette.background
            .ignoresSafeArea(edges: .top)
            .opacity(stage.isProcessing ? 0 : 1)
            .animation(reduceMotion ? nil : .smooth(duration: 0.9), value: stage.isProcessing)
        }
      }
      .safeAreaInset(edge: .bottom, spacing: 0) {
        VStack(spacing: 0) {
          AIComposerBar(
            text: $draft,
            attachment: $attachment,
            placeholder: "Memoraに話しかける",
            contextHint: "利用できる記録をもとに質問します",
            isConversation: true,
            offersIdleVoiceInput: true,
            isBusy: stage.isProcessing,
            onStop: stage.isProcessing ? { onStop() } : nil,
            keepsFocusAfterSubmit: true,
            onSubmit: { _ in false }
          )
        }
        .frame(maxWidth: MemoraSpacing.readingWidth)
        .padding(.horizontal, MemoraSpacing.screen)
        .frame(maxWidth: .infinity)
        .padding(.top, MemoraSpacing.xs)
        .padding(.bottom, MemoraSpacing.sm)
        .background(MemoraPalette.background)
      }
      .toolbar(.hidden, for: .navigationBar)
    }
  }

  private var userMessage: AIChatMessage {
    var message = AIChatMessage(role: .user, text: Self.question)
    message.id = Self.userID
    message.createdAt = Self.fixtureDate
    return message
  }

  private var assistantMessage: AIChatMessage {
    var message = AIChatMessage(role: .assistant, text: assistantText, isThinking: stage.isProcessing)
    message.id = Self.assistantID
    message.createdAt = Self.fixtureDate
    message.isAgentReply = true
    if !stage.isProcessing {
      message.finishedAt = Self.fixtureDate.addingTimeInterval(12)
    }
    return message
  }

  private var assistantText: String {
    switch stage {
    case .thinking: ""
    case .streaming: displayedText
    case .finished: Self.answer
    case .cancelled: "回答を停止しました。"
    }
  }
}
#endif
