import SwiftUI

/// A reply that could not be made stays in the conversation as a failed turn,
/// never as answer text with copy, share or read-aloud actions.
struct AIAnswerFailureCard: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  var failure: AIAnswerFailure
  var message: AIChatMessage

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(failure.isUnavailableConnection ? "つながっていません" : "回答できませんでした")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      if !failure.isUnavailableConnection {
        Text(failure.message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(MemoraPalette.textSecondary)
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
      }
      Text("質問は残してあります")
        .font(MemoraTypography.secondary)
        .foregroundStyle(MemoraPalette.textSecondary)
        .fixedSize(horizontal: false, vertical: true)
      let actionLayout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.sm))
        : AnyLayout(HStackLayout(spacing: MemoraSpacing.sm))
      actionLayout {
        Button("もう一度送る", icon: .arrowClockwise) {
          InteractionFeedback.shared.send(.tap)
          model.retryFailedAIAnswer(message.id)
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: MemoraSpacing.touchTarget))
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityIdentifier("ai.failure.retry")
        if let category = failure.settingsCategory {
          Button("設定を開く", icon: .gearshape) {
            InteractionFeedback.shared.send(.tap)
            model.openSettings(category)
          }
          .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: MemoraSpacing.touchTarget))
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("ai.failure.settings")
        }
      }
      .padding(.top, MemoraSpacing.xxs)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}
