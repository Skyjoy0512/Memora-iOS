import SwiftUI

/// A reply that could not be made stays in the conversation as a failed turn,
/// never as answer text with copy, share or read-aloud actions.
struct AIAnswerFailureCard: View {
  @Environment(MemoraModel.self) private var model
  @Environment(\.dynamicTypeSize) private var typeSize
  @Environment(\.memoraAuroraActive) private var auroraActive
  var failure: AIAnswerFailure
  var message: AIChatMessage
  @State private var retryFailure: String?
  @State private var isRetrying = false

  var body: some View {
    VStack(alignment: .leading, spacing: MemoraSpacing.sm) {
      Text(failure.isUnavailableConnection ? "つながっていません" : "回答できませんでした")
        .font(MemoraTypography.rowTitle)
        .foregroundStyle(MemoraPalette.textPrimary)
        .accessibilityAddTraits(.isHeader)
      if !failure.isUnavailableConnection {
        Text(failure.message)
          .font(MemoraTypography.secondary)
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
          .lineSpacing(MemoraSpacing.xs)
          .fixedSize(horizontal: false, vertical: true)
      }
      Text("質問は残してあります")
        .font(MemoraTypography.secondary)
        .foregroundStyle(memoraAuroraSecondary(auroraActive))
        .fixedSize(horizontal: false, vertical: true)
      let actionLayout = typeSize.isAccessibilitySize
        ? AnyLayout(VStackLayout(alignment: .leading, spacing: MemoraSpacing.sm))
        : AnyLayout(HStackLayout(spacing: MemoraSpacing.sm))
      if let retryFailure {
        Text(retryFailure)
          .font(MemoraTypography.secondary)
          .foregroundStyle(memoraAuroraSecondary(auroraActive))
          .fixedSize(horizontal: false, vertical: true)
          .accessibilityIdentifier("ai.failure.retryReason")
      }
      actionLayout {
        Button("もう一度送る", icon: .arrowClockwise) {
          guard !isRetrying else { return }
          InteractionFeedback.shared.send(.tap)
          isRetrying = true
          retryFailure = nil
          Task { @MainActor in
            let reason = await model.retryFailedAIAnswer(message.id)
            retryFailure = reason
            isRetrying = false
          }
        }
        .buttonStyle(MemoraButtonStyle(emphasis: .secondary, height: MemoraSpacing.touchTarget))
        .fixedSize(horizontal: false, vertical: true)
        .disabled(isRetrying)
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
